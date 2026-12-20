import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';

import '../support/harness.dart';

void main() {
  late Harness h;

  setUp(() => h = Harness());
  tearDown(() => h.close());

  test('a write shows up in reads at once, with no network at all', () async {
    h.server.online = false;
    await h.notes.create('a', {'title': 'first'});
    final read = await h.notes.get('a');
    expect(read!.data, {'title': 'first'});
    expect(read.dirty, isTrue);
    expect(read.version, isNull);
    expect(await h.engine.outbox.all(), hasLength(1));
  });

  test('queued() lists the waiting writes without internal types', () async {
    await h.notes.create('a', {'title': 'first'});
    await h.notes.create('b', {'title': 'second'});
    final queued = await h.store.queued();
    expect(queued.map((m) => m.entityId), ['a', 'b']);
    expect(queued.every((m) => m.state == MutationState.pending), isTrue);
  });

  test('update applies a patch over what the user sees', () async {
    await h.notes.create('a', {'title': 'first', 'done': false});
    await h.notes.update('a', {'done': true});
    expect((await h.notes.get('a'))!.data, {'title': 'first', 'done': true});
  });

  test('updating an entity that does not exist is an error', () async {
    await expectLater(
      h.notes.update('nope', {'x': 1}),
      throwsA(isA<StateError>()),
    );
    expect(await h.engine.outbox.all(), isEmpty);
  });

  test('creating an existing id is an error and queues nothing', () async {
    await h.notes.create('a', {'title': 'first'});
    await expectLater(
      h.notes.create('a', {'title': 'again'}),
      throwsA(isA<StateError>()),
    );
    expect(await h.engine.outbox.all(), hasLength(1));
  });

  test('deleting hides the entity and queues a delete', () async {
    h.server.seed('notes', 'a', {'title': 'x'});
    await h.engine.sync();
    await h.notes.delete('a');
    expect(await h.notes.get('a'), isNull);
    expect(await h.notes.getAll(), isEmpty);
    final queue = await h.engine.outbox.all();
    expect(queue.single.operation, MutationOperation.delete);
  });

  test('deleting an entity the server never saw queues nothing', () async {
    await h.notes.create('a', {'title': 'x'});
    await h.notes.delete('a');
    expect(await h.engine.outbox.all(), isEmpty);
    expect(
      await h.engine.entities.get(
        const EntityRef('notes', 'a'),
        includeDeleted: true,
      ),
      isNull,
    );
  });

  test('deleting something that is not there does nothing', () async {
    await h.notes.delete('ghost');
    expect(await h.engine.outbox.all(), isEmpty);
  });

  test('an id can be re-created after a delete', () async {
    h.server.seed('notes', 'a', {'title': 'old'});
    await h.engine.sync();
    await h.notes.delete('a');
    await h.notes.create('a', {'title': 'new'});
    expect((await h.notes.get('a'))!.data, {'title': 'new'});
    expect((await h.engine.outbox.all()).map((m) => m.operation), [
      MutationOperation.delete,
      MutationOperation.create,
    ]);
    final report = await h.engine.sync();
    expect(report.pushed, 2);
    expect(h.server.peek('notes', 'a'), {'title': 'new'});
    expect((await h.notes.get('a'))!.data, {'title': 'new'});
  });

  test('local writes are announced', () async {
    var count = 0;
    final sub = h.store.localChanges.listen((_) => count++);
    await h.notes.create('a', {'t': 1});
    await h.notes.update('a', {'t': 2});
    await sub.cancel();
    expect(count, 2);
  });

  test('watchAll emits the cache first, then the refreshed data', () async {
    h.server.seed('notes', 'a', {'title': 'old'});
    await h.engine.sync(); // Cache holds the old copy.
    h.clock.advance(const Duration(hours: 1)); // Stale now.
    h.server.serverEdit('notes', 'a', {'title': 'new'});

    final titles = h.notes.watchAll().map((l) => l.single.data['title']);
    await expectLater(titles, emitsInOrder(['old', 'new']));
  });

  test('a fresh collection is read without going to the server', () async {
    h.server.seed('notes', 'a', {'title': 'x'});
    await h.engine.sync();
    final before = h.server.pullCount;
    await h.notes.watchAll().first;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(h.server.pullCount, before);
  });

  test('a failed background refresh leaves the cache usable', () async {
    h.server.seed('notes', 'a', {'title': 'x'});
    await h.engine.sync();
    h.clock.advance(const Duration(hours: 1));
    h.server.online = false;
    final first = await h.notes.watchAll().first;
    expect(first.single.data['title'], 'x');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await h.notes.getAll(), hasLength(1));
  });

  test('newId yields distinct client-side ids', () {
    expect(h.notes.newId(), isNot(h.notes.newId()));
  });
}
