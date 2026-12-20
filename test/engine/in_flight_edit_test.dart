import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';

import '../support/harness.dart';

/// Holds the first push until the test lets it go.
class _Gated implements SyncRemote {
  _Gated(this.inner);

  final SyncRemote inner;
  final Completer<void> gate = Completer<void>();
  final Completer<void> entered = Completer<void>();
  bool _first = true;

  @override
  Future<PushResult> push(PushRequest request) async {
    if (_first) {
      _first = false;
      entered.complete();
      await gate.future;
    }
    return inner.push(request);
  }

  @override
  Future<PullPage> pull(PullRequest request) => inner.pull(request);
}

/// The engine reads the queue once, then delivers one write at a time. A
/// write that is still waiting its turn has not been "attempted", so an edit
/// may fold into it meanwhile. These tests edit during an in-flight push and
/// check that what reaches the server is the row as it is at send time.
void main() {
  late Harness h;
  late _Gated gated;
  tearDown(() => h.close());

  Future<void> setUpQueue() async {
    final base = Harness();
    gated = _Gated(base.server);
    await base.close();
    h = Harness(remote: gated, server: base.server);
    await h.notes.create('a', {'t': 1});
    await h.notes.create('b', {'t': 1});
  }

  test('an edit folded into a waiting write is what gets delivered', () async {
    await setUpQueue();
    final run = h.engine.sync();
    await gated.entered.future; // 'a' is on the wire, 'b' waits its turn.
    final before = (await h.engine.outbox.forEntity(
      const EntityRef('notes', 'b'),
    )).single;

    await h.notes.update('b', {'t': 2});
    final after = (await h.engine.outbox.forEntity(
      const EntityRef('notes', 'b'),
    )).single;
    expect(after.id, before.id, reason: 'folded into the same row');
    expect(after.idempotencyKey, isNot(before.idempotencyKey));

    gated.gate.complete();
    await run;

    final sentB = h.server.received.where((r) => r.entityId == 'b').toList();
    expect(sentB, hasLength(1));
    expect(sentB.single.payload, {'t': 2});
    expect(sentB.single.idempotencyKey, after.idempotencyKey);
    expect(h.server.peek('notes', 'b'), {'t': 2});
    expect(await h.engine.outbox.all(), isEmpty);
    final cached = (await h.notes.get('b'))!;
    expect(cached.data, {'t': 2});
    expect(cached.dirty, isFalse);
  });

  test('a write cancelled while waiting is never sent', () async {
    await setUpQueue();
    final run = h.engine.sync();
    await gated.entered.future;

    await h.notes.delete('b'); // Cancels the queued create.
    gated.gate.complete();
    final report = await run;

    expect(report.pushed, 1);
    expect(h.server.received.map((r) => r.entityId), ['a']);
    expect(h.server.peek('notes', 'b'), isNull);
    expect(await h.engine.outbox.all(), isEmpty);
  });

  test('an edit to the write in flight queues behind it', () async {
    await setUpQueue();
    final run = h.engine.sync();
    await gated.entered.future;

    await h.notes.update('a', {'t': 3});
    final queue = await h.engine.outbox.forEntity(
      const EntityRef('notes', 'a'),
    );
    expect(queue, hasLength(2), reason: 'the sent write is frozen');
    gated.gate.complete();
    await run;

    final sentA = h.server.received.where((r) => r.entityId == 'a').toList();
    expect(sentA.map((r) => r.payload), [
      {'t': 1},
      {'t': 3},
    ]);
    expect(sentA[0].idempotencyKey, isNot(sentA[1].idempotencyKey));
    expect(h.server.peek('notes', 'a'), {'t': 3});
    expect(await h.engine.outbox.all(), isEmpty);
  });

  test('beginAttempt returns the fresh row and freezes it', () async {
    await setUpQueue();
    final stale = (await h.engine.outbox.all()).last;
    await h.notes.update('b', {'t': 9});

    final fresh = (await h.engine.outbox.beginAttempt(stale.id))!;
    expect(fresh.payload, {'t': 9});
    expect(fresh.attempts, 1);

    await h.notes.update('b', {'t': 10});
    final queue = await h.engine.outbox.forEntity(
      const EntityRef('notes', 'b'),
    );
    expect(queue, hasLength(2), reason: 'frozen once the attempt began');
    expect(await h.engine.outbox.beginAttempt(9999), isNull);
  });
}
