import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';
import 'package:offline_sync/src/cache/entity_store.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late EntityStore entities;

  setUp(() {
    h = Harness();
    entities = h.engine.entities;
  });
  tearDown(() => h.close());

  const ref = EntityRef('notes', 'a');

  RemoteEntity remote(String id, int version, Map<String, Object?> data) =>
      RemoteEntity(id: id, version: version, data: data);

  group('applyRemotePage', () {
    test('stores server entities as clean, with base and version', () async {
      final r = await entities.applyRemotePage(
        'notes',
        upserts: [
          remote('a', 3, {'title': 'x'}),
        ],
        deletedIds: const [],
      );
      expect(r.applied, 1);
      final e = (await entities.get(ref))!;
      expect(e.dirty, isFalse);
      expect(e.version, 3);
      expect(e.base, {'title': 'x'});
      expect(e.data, {'title': 'x'});
    });

    test('never overwrites an entity with queued local writes', () async {
      await h.notes.create('a', {'title': 'mine'});
      final r = await entities.applyRemotePage(
        'notes',
        upserts: [
          remote('a', 9, {'title': 'theirs'}),
        ],
        deletedIds: const [],
      );
      expect(r.skippedDirty, 1);
      expect((await entities.get(ref))!.data, {'title': 'mine'});
    });

    test('ignores a page older than what the cache already has', () async {
      await entities.applyRemotePage(
        'notes',
        upserts: [
          remote('a', 5, {'title': 'new'}),
        ],
        deletedIds: const [],
      );
      await entities.applyRemotePage(
        'notes',
        upserts: [
          remote('a', 4, {'title': 'stale'}),
        ],
        deletedIds: const [],
      );
      expect((await entities.get(ref))!.data, {'title': 'new'});
    });

    test('applies tombstones, but not over local writes', () async {
      await entities.applyRemotePage(
        'notes',
        upserts: [
          remote('a', 1, {'t': 1}),
          remote('b', 1, {'t': 1}),
        ],
        deletedIds: const [],
      );
      await h.notes.update('b', {'t': 2});
      final r = await entities.applyRemotePage(
        'notes',
        upserts: const [],
        deletedIds: ['a', 'b', 'ghost'],
      );
      expect(r.applied, 1);
      expect(r.skippedDirty, 1);
      expect(await entities.get(ref), isNull);
      expect(await entities.get(const EntityRef('notes', 'b')), isNotNull);
    });
  });

  group('rebuild keeps data = fold(base, queued writes)', () {
    Mutation m(int id, MutationOperation op, Map<String, Object?> payload) =>
        Mutation(
          id: id,
          collection: 'notes',
          entityId: 'a',
          operation: op,
          payload: payload,
          idempotencyKey: 'k$id',
          attempts: 0,
          state: MutationState.pending,
          createdAt: DateTime.utc(2026),
        );

    test('replays queued updates over the base', () async {
      await entities.rebuild(
        ref,
        base: {'title': 'b', 'done': false},
        version: 2,
        queued: [
          m(1, MutationOperation.update, {'title': 'x'}),
          m(2, MutationOperation.update, {'done': true}),
        ],
      );
      final e = (await entities.get(ref))!;
      expect(e.data, {'title': 'x', 'done': true});
      expect(e.base, {'title': 'b', 'done': false});
      expect(e.dirty, isTrue);
    });

    test('with nothing queued the row is clean', () async {
      await entities.rebuild(ref, base: {'t': 1}, version: 2, queued: const []);
      final e = (await entities.get(ref))!;
      expect(e.dirty, isFalse);
      expect(e.data, {'t': 1});
    });

    test('a queued delete hides the row', () async {
      await entities.rebuild(
        ref,
        base: {'t': 1},
        version: 2,
        queued: [m(1, MutationOperation.delete, const {})],
      );
      expect(await entities.get(ref), isNull);
      expect(await entities.get(ref, includeDeleted: true), isNotNull);
    });

    test('no base and nothing queued removes the row', () async {
      await h.notes.create('a', {'t': 1});
      await entities.rebuild(ref, base: null, version: null, queued: const []);
      expect(await entities.get(ref, includeDeleted: true), isNull);
    });
  });

  test(
    'acknowledging a write that was deleted meanwhile is harmless',
    () async {
      final m = Mutation(
        id: 1,
        collection: 'notes',
        entityId: 'gone',
        operation: MutationOperation.create,
        payload: const {'t': 1},
        idempotencyKey: 'k',
        attempts: 1,
        state: MutationState.pending,
        createdAt: DateTime.utc(2026),
      );
      await entities.acknowledge(
        m,
        version: 1,
        serverEntity: null,
        remaining: const [],
      );
      expect(await entities.list('notes'), isEmpty);
    },
  );

  test('watchCollection emits on local and remote changes', () async {
    final sizes = entities.watchCollection('notes').map((l) => l.length);
    final expectation = expectLater(sizes, emitsInOrder([0, 1, 2]));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await h.notes.create('a', {'t': 1});
    await entities.applyRemotePage(
      'notes',
      upserts: [
        remote('b', 1, {'t': 2}),
      ],
      deletedIds: const [],
    );
    await expectation;
  });
}
