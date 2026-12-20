import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';

import '../support/harness.dart';

void main() {
  late Harness h;

  setUp(() => h = Harness(pageSize: 100));
  tearDown(() => h.close());

  test('pulls every page and remembers where it stopped', () async {
    for (var i = 0; i < 250; i++) {
      h.server.seed('notes', 'n$i', {'i': i});
    }
    final report = await h.engine.sync();
    expect(report.pulled, 250);
    expect(h.server.pullCount, 3);
    expect(await h.notes.getAll(), hasLength(250));
    expect(await h.engine.cursors.cursorOf('notes'), isNotNull);

    // The next run asks only for what changed.
    h.server.serverEdit('notes', 'n7', {'i': 'edited'});
    final again = await h.engine.sync();
    expect(again.pulled, 1);
    expect((await h.notes.get('n7'))!.data['i'], 'edited');
  });

  test('applies tombstones', () async {
    h.server.seed('notes', 'a', {'t': 1});
    h.server.seed('notes', 'b', {'t': 1});
    await h.engine.sync();
    h.server.serverDelete('notes', 'a');
    await h.engine.sync();
    expect((await h.notes.getAll()).map((e) => e.id), ['b']);
  });

  test('a page that fails halfway keeps what it applied', () async {
    for (var i = 0; i < 150; i++) {
      h.server.seed('notes', 'n$i', {'i': i});
    }
    final remote = _FailSecondPage(h.server);
    await h.close();
    h = Harness(remote: remote, pageSize: 100, server: h.server);

    final report = await h.engine.sync();
    expect(report.pullFailures, 1);
    expect(report.outcome, SyncOutcome.partial);
    expect(await h.notes.getAll(), hasLength(100));

    remote.fail = false;
    final next = await h.engine.sync();
    expect(next.outcome, SyncOutcome.completed);
    expect(await h.notes.getAll(), hasLength(150));
  });

  test('a failed pull leaves the cache and the freshness alone', () async {
    h.server.seed('notes', 'a', {'t': 1});
    await h.engine.sync();
    final syncedAt = await h.engine.cursors.lastSyncedAt('notes');

    h.clock.advance(const Duration(hours: 1));
    h.server.failNextPull = const SyncRemoteException.http(503);
    final report = await h.engine.sync();

    expect(report.pullFailures, 1);
    expect(await h.notes.getAll(), hasLength(1));
    expect(await h.engine.cursors.lastSyncedAt('notes'), syncedAt);
    expect(
      await h.engine.cursors.isStale('notes', const Duration(minutes: 5)),
      isTrue,
    );
  });

  test(
    'a server that never advances the cursor cannot loop the client',
    () async {
      final stuck = _Stuck();
      await h.close();
      h = Harness(remote: stuck);
      final report = await h.engine.sync();
      expect(report.outcome, SyncOutcome.completed);
      expect(stuck.pulls, 2, reason: 'the second page repeated the cursor');
    },
  );

  test('refresh pulls only the named collection and pushes nothing', () async {
    await h.close();
    h = Harness(collections: const ['notes', 'tags']);
    h.server.seed('notes', 'a', {'t': 1});
    h.server.seed('tags', 'x', {'t': 1});
    await h.notes.create('local', {'t': 1});

    final report = await h.engine.sync(collections: {'tags'}, push: false);
    expect(report.pulled, 1);
    expect(h.server.received, isEmpty);
    expect(await h.notes.getAll(), hasLength(1));
    expect(await h.engine.cursors.cursorOf('notes'), isNull);
  });

  test('a pull that finds a dirty entity reports it', () async {
    h.server.seed('notes', 'a', {'t': 1});
    await h.engine.sync();
    await h.notes.update('a', {'t': 2});
    h.server.serverEdit('notes', 'a', {'t': 3});
    final report = await h.engine.sync(push: false);
    expect(report.skippedDirty, 1);
    expect(report.pulled, 0);
  });
}

class _FailSecondPage implements SyncRemote {
  _FailSecondPage(this.inner);

  final SyncRemote inner;
  bool fail = true;
  int pages = 0;

  @override
  Future<PushResult> push(PushRequest request) => inner.push(request);

  @override
  Future<PullPage> pull(PullRequest request) {
    pages++;
    if (fail && pages == 2) throw const SyncRemoteException.http(500);
    return inner.pull(request);
  }
}

class _Stuck implements SyncRemote {
  int pulls = 0;

  @override
  Future<PushResult> push(PushRequest request) =>
      throw UnimplementedError('no pushes expected');

  @override
  Future<PullPage> pull(PullRequest request) async {
    pulls++;
    return const PullPage(nextCursor: 'same', hasMore: true);
  }
}
