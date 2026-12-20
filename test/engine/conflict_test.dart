import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';

import '../support/harness.dart';

void main() {
  late Harness h;

  Future<void> start({ConflictResolver? resolver}) async {
    h = Harness(resolver: resolver);
    h.server.seed('notes', 'a', {'title': 'base title', 'body': 'base body'});
    await h.engine.sync(); // The cache now has the entity at version 1.
  }

  tearDown(() => h.close());

  Future<Mutation> only() async => (await h.engine.outbox.all()).single;

  test(
    'the pull does not overwrite an edited entity, the push finds out',
    () async {
      await start();
      await h.notes.update('a', {'title': 'mine'});
      h.server.serverEdit('notes', 'a', {'body': 'theirs'});

      final pulled = await h.engine.sync(push: false);
      expect(pulled.skippedDirty, 1);
      expect((await h.notes.get('a'))!.data['body'], 'base body');
    },
  );

  group('three-way merge (default)', () {
    test('edits to different fields both survive', () async {
      await start();
      await h.notes.update('a', {'title': 'mine'});
      h.server.serverEdit('notes', 'a', {'body': 'theirs'});

      final report = await h.engine.sync();

      expect(report.conflictsResolved, 1);
      expect(report.pushed, 1);
      expect(report.outcome, SyncOutcome.completed);
      expect(h.server.peek('notes', 'a'), {'title': 'mine', 'body': 'theirs'});
      final e = (await h.notes.get('a'))!;
      expect(e.data, {'title': 'mine', 'body': 'theirs'});
      expect(e.dirty, isFalse);
      expect(e.version, 3);
    });

    test('the retry is a new request with the new base version', () async {
      await start();
      await h.notes.update('a', {'title': 'mine'});
      final firstKey = (await only()).idempotencyKey;
      h.server.serverEdit('notes', 'a', {'body': 'theirs'});
      await h.engine.sync();

      expect(h.server.received, hasLength(2));
      expect(h.server.received[0].baseVersion, 1);
      expect(h.server.received[1].baseVersion, 2);
      expect(h.server.received[1].idempotencyKey, isNot(firstKey));
    });

    test('later queued edits are replayed over the new base', () async {
      await start();
      h.server.failNextPush(
        const SyncRemoteException.http(503),
      ); // Freeze the first write.
      await h.notes.update('a', {'title': 'one'});
      await h.engine.sync();
      await h.notes.update('a', {'done': true});
      h.server.serverEdit('notes', 'a', {'body': 'theirs'});
      h.clock.advance(const Duration(minutes: 1));

      await h.engine.sync();
      expect(h.server.peek('notes', 'a'), {
        'title': 'one',
        'body': 'theirs',
        'done': true,
      });
    });

    test('a field both changed: the local value wins by default', () async {
      await start();
      await h.notes.update('a', {'title': 'mine'});
      h.server.serverEdit('notes', 'a', {'title': 'theirs'});
      await h.engine.sync();
      expect(h.server.peek('notes', 'a')!['title'], 'mine');
    });

    test('preferServer yields to the server and drops the write', () async {
      await start(
        resolver: const ThreeWayMergeResolver(
          onFieldConflict: FieldConflictPolicy.preferServer,
        ),
      );
      await h.notes.update('a', {'title': 'mine'});
      h.server.serverEdit('notes', 'a', {'title': 'theirs'});
      final report = await h.engine.sync();

      expect(report.conflictsResolved, 1);
      expect(report.pushed, 0);
      expect(await h.engine.outbox.all(), isEmpty);
      final e = (await h.notes.get('a'))!;
      expect(e.data['title'], 'theirs');
      expect(e.dirty, isFalse);
    });
  });

  group('whole-entity policies', () {
    test('server wins: the local edit is dropped', () async {
      await start(resolver: const ServerWinsResolver());
      await h.notes.update('a', {'title': 'mine'});
      h.server.serverEdit('notes', 'a', {'title': 'theirs'});
      await h.engine.sync();
      expect((await h.notes.get('a'))!.data['title'], 'theirs');
      expect(h.server.peek('notes', 'a')!['title'], 'theirs');
    });

    test('client wins: the local edit is replayed over the server', () async {
      await start(resolver: const ClientWinsResolver());
      await h.notes.update('a', {'title': 'mine'});
      h.server.serverEdit('notes', 'a', {'title': 'theirs', 'body': 'theirs'});
      await h.engine.sync();
      expect(h.server.peek('notes', 'a'), {'title': 'mine', 'body': 'theirs'});
    });
  });

  group('the entity was deleted on the server', () {
    test('escalate keeps the local edit for a human', () async {
      await start();
      await h.notes.update('a', {'title': 'mine'});
      h.server.serverDelete('notes', 'a');
      final report = await h.engine.sync();

      expect(report.needsAttention, 1);
      final m = await only();
      expect(m.failureCode, 'CONFLICT');
      expect(m.conflictSnapshot!['data'], isNull);
      expect(m.payload, {'title': 'mine'});
      expect((await h.notes.get('a'))!.data['title'], 'mine');
    });

    test('recreate brings it back with the local copy', () async {
      await start(
        resolver: const ThreeWayMergeResolver(
          onDeletedOnServer: DeletedOnServerPolicy.recreate,
        ),
      );
      await h.notes.update('a', {'title': 'mine'});
      h.server.serverDelete('notes', 'a');
      await h.engine.sync();
      expect(h.server.peek('notes', 'a'), {
        'title': 'mine',
        'body': 'base body',
      });
    });

    test('acceptDeletion removes it locally', () async {
      await start(
        resolver: const ThreeWayMergeResolver(
          onDeletedOnServer: DeletedOnServerPolicy.acceptDeletion,
        ),
      );
      await h.notes.update('a', {'title': 'mine'});
      h.server.serverDelete('notes', 'a');
      await h.engine.sync();
      expect(await h.notes.get('a'), isNull);
      expect(await h.engine.outbox.all(), isEmpty);
    });

    test('deleting what the server already deleted is fine', () async {
      await start();
      await h.notes.delete('a');
      h.server.serverDelete('notes', 'a');
      final report = await h.engine.sync();
      expect(report.outcome, SyncOutcome.completed);
      expect(await h.notes.getAll(), isEmpty);
    });
  });

  group('escalated conflicts', () {
    Future<void> escalated() async {
      await start(
        resolver: const ThreeWayMergeResolver(
          onFieldConflict: FieldConflictPolicy.escalate,
        ),
      );
      await h.notes.update('a', {'title': 'mine'});
      h.server.serverEdit('notes', 'a', {'title': 'theirs'});
      await h.engine.sync();
    }

    test('are parked with both sides', () async {
      await escalated();
      final m = await only();
      expect(m.state, MutationState.needsAttention);
      expect(m.conflictSnapshot, {
        'version': 2,
        'data': {'title': 'theirs', 'body': 'base body'},
      });
      expect(m.payload, {'title': 'mine'});
      expect((await h.engine.outbox.summary()).needsAttention, 1);
    });

    test('keepMine delivers the local write over the server copy', () async {
      await escalated();
      await h.engine.resolveConflict(
        (await only()).id,
        ConflictChoice.keepMine,
      );
      final report = await h.engine.sync();
      expect(report.pushed, 1);
      expect(h.server.peek('notes', 'a')!['title'], 'mine');
    });

    test('keepTheirs drops the write and shows the server copy', () async {
      await escalated();
      await h.engine.resolveConflict(
        (await only()).id,
        ConflictChoice.keepTheirs,
      );
      expect(await h.engine.outbox.all(), isEmpty);
      final e = (await h.notes.get('a'))!;
      expect(e.data['title'], 'theirs');
      expect(e.dirty, isFalse);
      expect(e.version, 2);
    });

    test('resolving something that is not a conflict is an error', () async {
      await start();
      h.server.validate = (_) => 'NO';
      await h.notes.update('a', {'title': 'x'});
      await h.engine.sync();
      await expectLater(
        h.engine.resolveConflict((await only()).id, ConflictChoice.keepMine),
        throwsStateError,
      );
    });
  });

  test('two clients cannot ping-pong forever', () async {
    final remote = _AlwaysConflicts();
    h = Harness(remote: remote, resolver: const ClientWinsResolver());
    await h.engine.entities.applyRemotePage(
      'notes',
      upserts: [
        const RemoteEntity(id: 'a', version: 1, data: {'t': 0}),
      ],
      deletedIds: const [],
    );
    await h.notes.update('a', {'t': 1});

    final report = await h.engine.sync();
    expect(remote.pushes, 4, reason: '1 delivery + 3 rebases');
    expect(report.needsAttention, 1);
    expect((await only()).failureCode, 'CONFLICT_RETRY_LIMIT');
  });
}

class _AlwaysConflicts implements SyncRemote {
  int pushes = 0;
  int version = 1;

  @override
  Future<PushResult> push(PushRequest request) async {
    pushes++;
    version++;
    return PushConflict(serverVersion: version, serverEntity: {'t': version});
  }

  @override
  Future<PullPage> pull(PullRequest request) async => const PullPage();
}
