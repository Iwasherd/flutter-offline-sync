import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';
import 'package:offline_sync/src/outbox/outbox_store.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late OutboxStore outbox;

  setUp(() {
    h = Harness();
    outbox = h.engine.outbox;
  });
  tearDown(() => h.close());

  const note = EntityRef('notes', 'a');

  Future<Mutation?> enqueue(
    MutationOperation op, [
    Map<String, Object?> payload = const {},
    EntityRef entity = note,
  ]) => outbox.enqueue(entity: entity, operation: op, payload: payload);

  group('coalescing', () {
    test('an update folds into a queued create', () async {
      await enqueue(MutationOperation.create, {'title': 'a', 'done': false});
      await enqueue(MutationOperation.update, {'done': true});
      final queue = await outbox.all();
      expect(queue, hasLength(1));
      expect(queue.single.operation, MutationOperation.create);
      expect(queue.single.payload, {'title': 'a', 'done': true});
    });

    test('updates merge field by field, the last write wins', () async {
      await enqueue(MutationOperation.update, {'title': 'x', 'body': 'b'});
      await enqueue(MutationOperation.update, {'title': 'y'});
      expect((await outbox.all()).single.payload, {'title': 'y', 'body': 'b'});
    });

    test(
      'a delete cancels a queued create: nothing to tell the server',
      () async {
        await enqueue(MutationOperation.create, {'title': 'a'});
        expect(await enqueue(MutationOperation.delete), isNull);
        expect(await outbox.all(), isEmpty);
      },
    );

    test('a delete replaces a queued update', () async {
      await enqueue(MutationOperation.update, {'title': 'a'});
      await enqueue(MutationOperation.delete);
      final queue = await outbox.all();
      expect(queue.single.operation, MutationOperation.delete);
      expect(queue.single.payload, isEmpty);
    });

    test('a changed write is a new request: the key changes', () async {
      final first = await enqueue(MutationOperation.update, {'title': 'x'});
      final merged = await enqueue(MutationOperation.update, {'body': 'y'});
      expect(merged!.id, first!.id);
      expect(merged.idempotencyKey, isNot(first.idempotencyKey));
    });

    test('writes to other entities are never merged', () async {
      await enqueue(MutationOperation.update, {'title': 'x'});
      await enqueue(MutationOperation.update, {
        'title': 'y',
      }, const EntityRef('notes', 'b'));
      expect(await outbox.all(), hasLength(2));
    });

    test('a create after a queued delete is appended, not merged', () async {
      final first = await enqueue(MutationOperation.update, {'t': 1});
      await outbox.beginAttempt(first!.id); // The update may have been sent.
      await enqueue(MutationOperation.delete);
      await enqueue(MutationOperation.create, {'t': 2});
      expect((await outbox.all()).map((m) => m.operation), [
        MutationOperation.update,
        MutationOperation.delete,
        MutationOperation.create,
      ]);
    });
  });

  group('a write that may have reached the server is frozen', () {
    test('after an attempt, new writes queue behind it', () async {
      final first = await enqueue(MutationOperation.update, {'title': 'x'});
      await outbox.beginAttempt(first!.id);
      await enqueue(MutationOperation.update, {'title': 'y'});
      final queue = await outbox.all();
      expect(queue, hasLength(2));
      expect(queue.first.payload, {'title': 'x'});
      expect(queue.first.idempotencyKey, first.idempotencyKey);
    });

    test('a refunded attempt makes it editable again', () async {
      final first = await enqueue(MutationOperation.update, {'title': 'x'});
      await outbox.beginAttempt(first!.id);
      await outbox.refundAttempt(first.id);
      await enqueue(MutationOperation.update, {'title': 'y'});
      expect(await outbox.all(), hasLength(1));
    });

    test('a write waiting for a backoff is frozen too', () async {
      final first = await enqueue(MutationOperation.update, {'title': 'x'});
      await outbox.beginAttempt(first!.id);
      await outbox.scheduleRetry(
        first.id,
        h.clock().add(const Duration(seconds: 5)),
        'HTTP_503',
      );
      await outbox.refundAttempt(first.id);
      await enqueue(MutationOperation.update, {'title': 'y'});
      expect(await outbox.all(), hasLength(2));
    });

    test('a refund never goes below zero', () async {
      final first = await enqueue(MutationOperation.update, {'title': 'x'});
      await outbox.refundAttempt(first!.id);
      expect((await outbox.byId(first.id))!.attempts, 0);
    });
  });

  group('delivery order', () {
    test('only the head of an entity chain is due', () async {
      final a1 = await enqueue(MutationOperation.update, {'n': 1});
      await outbox.beginAttempt(a1!.id);
      await enqueue(MutationOperation.update, {'n': 2});
      final due = await outbox.dueHeads();
      expect(due.map((m) => m.id), [a1.id]);
    });

    test('different entities are independent', () async {
      await enqueue(MutationOperation.update, {'n': 1});
      await enqueue(MutationOperation.update, {
        'n': 1,
      }, const EntityRef('notes', 'b'));
      expect(await outbox.dueHeads(), hasLength(2));
    });

    test('a backed-off head holds back its chain, not others', () async {
      final a1 = await enqueue(MutationOperation.update, {'n': 1});
      await outbox.beginAttempt(a1!.id);
      await enqueue(MutationOperation.update, {'n': 2});
      final b = await enqueue(MutationOperation.update, {
        'n': 1,
      }, const EntityRef('notes', 'b'));
      await outbox.scheduleRetry(
        a1.id,
        h.clock().add(const Duration(seconds: 10)),
        'HTTP_503',
      );
      expect((await outbox.dueHeads()).map((m) => m.id), [b!.id]);
      h.clock.advance(const Duration(seconds: 10));
      expect((await outbox.dueHeads()).map((m) => m.id), [a1.id, b.id]);
    });

    test('a parked write blocks its chain until requeued', () async {
      final a1 = await enqueue(MutationOperation.update, {'n': 1});
      await outbox.beginAttempt(a1!.id);
      await enqueue(MutationOperation.update, {'n': 2});
      await outbox.park(a1.id, 'VALIDATION_FAILED');
      expect(await outbox.dueHeads(), isEmpty);
      await outbox.requeue(a1.id);
      final due = await outbox.dueHeads();
      expect(due.single.id, a1.id);
      expect(due.single.attempts, 0);
      expect(due.single.failureCode, isNull);
    });

    test('a chain key can tie a child to its parent', () async {
      final parentCreate = await enqueue(MutationOperation.create, {
        'title': 'p',
      }, const EntityRef('posts', 'p1'));
      await outbox.beginAttempt(parentCreate!.id);
      await enqueue(MutationOperation.create, {
        'text': 'c',
      }, const EntityRef('comments', 'c1'));
      String byPost(EntityRef e) =>
          e.collection == 'comments' ? 'posts/p1' : e.toString();
      final due = await outbox.dueHeads(chainKey: byPost);
      expect(due.map((m) => m.collection), ['posts']);
    });

    test('nextDueAt is the earliest pending backoff', () async {
      final a = await enqueue(MutationOperation.update, {'n': 1});
      final b = await enqueue(MutationOperation.update, {
        'n': 1,
      }, const EntityRef('notes', 'b'));
      expect(await outbox.nextDueAt(), isNull);
      final now = h.clock();
      await outbox.scheduleRetry(
        a!.id,
        now.add(const Duration(seconds: 30)),
        'X',
      );
      await outbox.scheduleRetry(
        b!.id,
        now.add(const Duration(seconds: 5)),
        'X',
      );
      expect(await outbox.nextDueAt(), now.add(const Duration(seconds: 5)));
    });
  });

  test('summary counts pending, retrying and parked writes', () async {
    final a = await enqueue(MutationOperation.update, {'n': 1});
    final b = await enqueue(MutationOperation.update, {
      'n': 1,
    }, const EntityRef('notes', 'b'));
    await enqueue(MutationOperation.update, {
      'n': 1,
    }, const EntityRef('notes', 'c'));
    await outbox.beginAttempt(a!.id);
    await outbox.scheduleRetry(
      a.id,
      h.clock().add(const Duration(seconds: 1)),
      'X',
    );
    await outbox.park(b!.id, 'REJECTED');
    expect(
      await outbox.summary(),
      const QueueSummary(pending: 2, retrying: 1, needsAttention: 1),
    );
  });

  test('rebase gives a new key, a fresh budget and a new base', () async {
    final m = await enqueue(MutationOperation.update, {'n': 1});
    await outbox.beginAttempt(m!.id);
    await outbox.rebase(m.id, payload: {'n': 2}, baseVersion: 7);
    final after = (await outbox.byId(m.id))!;
    expect(after.payload, {'n': 2});
    expect(after.baseVersion, 7);
    expect(after.attempts, 0);
    expect(after.idempotencyKey, isNot(m.idempotencyKey));
  });
}
