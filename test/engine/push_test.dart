import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late List<SyncEvent> events;

  setUp(() {
    events = [];
    h = Harness(observer: events.add);
  });
  tearDown(() => h.close());

  Future<void> swap(Harness next) async {
    await h.close();
    h = next;
  }

  Future<Mutation> only() async => (await h.engine.outbox.all()).single;

  test('delivers a create and settles the cache', () async {
    await h.notes.create('a', {'title': 'hi'});
    final report = await h.engine.sync();

    expect(report.outcome, SyncOutcome.completed);
    expect(report.pushed, 1);
    expect(h.server.peek('notes', 'a'), {'title': 'hi'});
    expect(await h.engine.outbox.all(), isEmpty);
    final cached = (await h.notes.get('a'))!;
    expect(cached.dirty, isFalse);
    expect(cached.version, 1);
    expect(cached.base, {'title': 'hi'});
  });

  test(
    'sends the idempotency key and the cached version as precondition',
    () async {
      h.server.seed('notes', 'a', {'title': 'x'});
      await h.engine.sync(); // Cache at version 1.
      await h.notes.update('a', {'title': 'y'});
      final queuedKey = (await only()).idempotencyKey;
      await h.engine.sync();

      final request = h.server.received.single;
      expect(request.idempotencyKey, queuedKey);
      expect(request.baseVersion, 1);
      expect(request.operation, MutationOperation.update);
      expect(request.payload, {'title': 'y'});
    },
  );

  test(
    'a lost response is retried under the same key and applies once',
    () async {
      h.server.failNextPush(
        TimeoutException('response lost'),
        applyFirst: true,
      );
      await h.notes.create('a', {'title': 'hi'});

      final first = await h.engine.sync();
      expect(first.retriesScheduled, 1);
      expect(h.server.applyCount, 1, reason: 'the server applied it');
      expect((await only()).attempts, 1);

      h.clock.advance(const Duration(seconds: 3));
      final second = await h.engine.sync();
      expect(second.pushed, 1);
      expect(h.server.applyCount, 1, reason: 'the replay was de-duplicated');
      expect(
        h.server.received.map((r) => r.idempotencyKey).toSet(),
        hasLength(1),
      );
      expect((await h.notes.get('a'))!.dirty, isFalse);
    },
  );

  group('retries', () {
    test('back off exponentially and never run early', () async {
      h.server.failNextPush(const SyncRemoteException.http(503), times: 3);
      await h.notes.create('a', {'title': 'hi'});
      final t0 = h.clock();

      var report = await h.engine.sync();
      expect(report.outcome, SyncOutcome.partial);
      expect(report.nextWakeAt, t0.add(const Duration(seconds: 2)));

      // Too early: nothing is attempted.
      h.clock.advance(const Duration(seconds: 1));
      report = await h.engine.sync();
      expect(report.pushed, 0);
      expect(h.server.received, hasLength(1));

      h.clock.advance(const Duration(seconds: 1)); // t0 + 2s
      report = await h.engine.sync();
      expect(h.server.received, hasLength(2));
      expect(report.nextWakeAt, h.clock().add(const Duration(seconds: 4)));

      h.clock.advance(const Duration(seconds: 4));
      report = await h.engine.sync();
      expect(report.nextWakeAt, h.clock().add(const Duration(seconds: 8)));

      h.clock.advance(const Duration(seconds: 8));
      report = await h.engine.sync();
      expect(report.pushed, 1);
      expect(report.outcome, SyncOutcome.completed);
    });

    test('a Retry-After from the server is honoured', () async {
      h.server.failNextPush(
        const SyncRemoteException.http(429, retryAfter: Duration(seconds: 45)),
      );
      await h.notes.create('a', {'title': 'hi'});
      final report = await h.engine.sync();
      expect(report.nextWakeAt, h.clock().add(const Duration(seconds: 45)));
    });

    test('run out and the write needs attention, payload intact', () async {
      await swap(
        Harness(
          observer: events.add,
          retry: RetryPolicy(maxAttempts: 3, backoff: Backoff(jitterRatio: 0)),
        ),
      );
      h.server.failNextPush(const SyncRemoteException.http(503), times: 10);
      await h.notes.create('a', {'title': 'precious'});

      for (var i = 0; i < 3; i++) {
        await h.engine.sync();
        h.clock.advance(const Duration(minutes: 10));
      }
      final m = await only();
      expect(m.state, MutationState.needsAttention);
      expect(m.failureCode, 'HTTP_503');
      expect(m.payload, {'title': 'precious'});
      expect(m.attempts, 3);

      // Parked writes are not retried on their own.
      final before = h.server.received.length;
      await h.engine.sync();
      expect(h.server.received, hasLength(before));
      expect(events.map((e) => e.kind), contains(SyncEventKind.retryLimit));
    });

    test('a manual retry gives a parked write a fresh budget', () async {
      await swap(
        Harness(
          retry: RetryPolicy(maxAttempts: 1, backoff: Backoff(jitterRatio: 0)),
        ),
      );
      h.server.failNextPush(const SyncRemoteException.http(503));
      await h.notes.create('a', {'title': 'hi'});
      await h.engine.sync();
      expect((await only()).state, MutationState.needsAttention);

      await h.engine.retry((await only()).id);
      final report = await h.engine.sync();
      expect(report.pushed, 1);
    });

    test('"server not ready" waits without using up attempts', () async {
      final remote = _Scripted(h.server)
        ..script.addAll([const PushRetryLater('MIGRATION_PENDING')]);
      await swap(Harness(remote: remote));
      await h.notes.create('a', {'title': 'hi'});

      final report = await h.engine.sync();
      expect(report.retriesScheduled, 1);
      final m = await only();
      expect(m.attempts, 0);
      expect(m.state, MutationState.pending);
      expect(m.failureCode, 'MIGRATION_PENDING');
      expect(m.nextAttemptAt, isNotNull);

      h.clock.advance(const Duration(minutes: 1));
      expect((await h.engine.sync()).pushed, 1);
    });
  });

  group('failures that must not cost an attempt', () {
    test('offline stops the run and leaves the write untouched', () async {
      h.server.online = false;
      await h.notes.create('a', {'title': 'hi'});
      final report = await h.engine.sync();

      expect(report.outcome, SyncOutcome.offline);
      expect(h.engine.phase.value, SyncPhase.offline);
      final m = await only();
      expect(m.attempts, 0);
      expect(m.nextAttemptAt, isNull);
      expect(report.nextWakeAt, isNull);
    });

    test('offline stops before the pull as well', () async {
      h.server.online = false;
      await h.notes.create('a', {'title': 'hi'});
      await h.engine.sync();
      expect(h.server.pullCount, 0);
    });

    test('a write can still be edited after an offline failure', () async {
      h.server.online = false;
      await h.notes.create('a', {'title': 'hi'});
      await h.engine.sync();
      await h.notes.update('a', {'title': 'edited'});
      expect(await h.engine.outbox.all(), hasLength(1));
      h.server.online = true;
      await h.engine.sync();
      expect(h.server.peek('notes', 'a'), {'title': 'edited'});
    });

    test('a rejected session stops the run and asks for sign-in', () async {
      h.server.failNextPush(const SyncRemoteException.http(401));
      await h.notes.create('a', {'title': 'hi'});
      final report = await h.engine.sync();

      expect(report.outcome, SyncOutcome.authRequired);
      expect(h.engine.phase.value, SyncPhase.authRequired);
      expect((await only()).attempts, 0);

      expect((await h.engine.sync()).pushed, 1);
      expect(h.engine.phase.value, SyncPhase.idle);
    });
  });

  group('permanent failures', () {
    test('a 422 parks the write with its code', () async {
      h.server.failNextPush(
        const SyncRemoteException.http(422, code: 'VALIDATION_FAILED'),
      );
      await h.notes.create('a', {'title': ''});
      final report = await h.engine.sync();

      expect(report.needsAttention, 1);
      final m = await only();
      expect(m.state, MutationState.needsAttention);
      expect(m.failureCode, 'VALIDATION_FAILED');
      expect(report.outcome, SyncOutcome.partial);
    });

    test('a server-side rejection result parks the write', () async {
      h.server.validate = (r) =>
          r.payload['title'] == '' ? 'EMPTY_TITLE' : null;
      await h.notes.create('a', {'title': ''});
      await h.engine.sync();
      expect((await only()).failureCode, 'EMPTY_TITLE');
    });

    test('discarding a rejected create removes it locally', () async {
      h.server.validate = (_) => 'NO';
      await h.notes.create('a', {'title': 'x'});
      await h.engine.sync();
      await h.engine.discard((await only()).id);
      expect(await h.notes.getAll(), isEmpty);
      expect(await h.engine.outbox.all(), isEmpty);
    });

    test('discarding a rejected edit restores the confirmed state', () async {
      h.server.seed('notes', 'a', {'title': 'confirmed'});
      await h.engine.sync();
      h.server.validate = (_) => 'NO';
      await h.notes.update('a', {'title': 'rejected'});
      await h.engine.sync();
      await h.engine.discard((await only()).id);

      final e = (await h.notes.get('a'))!;
      expect(e.data, {'title': 'confirmed'});
      expect(e.dirty, isFalse);
    });

    test('a parked write holds back later writes to the same entity', () async {
      h.server.seed('notes', 'a', {'title': 'x'});
      await h.engine.sync();
      h.server.failNextPush(const SyncRemoteException.http(400));
      await h.notes.update('a', {'title': 'one'});
      await h.engine.sync(); // Parked; frozen because it was attempted.
      await h.notes.update('a', {'title': 'two'});
      final before = h.server.received.length;
      await h.engine.sync();
      expect(h.server.received, hasLength(before));
      expect(await h.engine.outbox.all(), hasLength(2));
    });
  });

  group('ordering', () {
    test(
      'writes of one entity are delivered in order, one at a time',
      () async {
        h.server.seed('notes', 'a', {'title': 'x'});
        await h.engine.sync();
        h.server.failNextPush(TimeoutException('t'), applyFirst: true);
        await h.notes.update('a', {'title': 'one'});
        await h.engine.sync(); // Attempted, so frozen.
        await h.notes.update('a', {'done': true});
        h.clock.advance(const Duration(minutes: 1));
        final report = await h.engine.sync();

        expect(report.pushed, 2);
        expect(h.server.received.map((r) => r.payload), [
          {'title': 'one'},
          {'title': 'one'}, // The replay.
          {'done': true},
        ]);
        expect(h.server.peek('notes', 'a'), {'title': 'one', 'done': true});
      },
    );

    test('one entity failing does not hold back another', () async {
      h.server.failNextPush(const SyncRemoteException.http(500));
      await h.notes.create('a', {'t': 1});
      await h.notes.create('b', {'t': 2});
      final report = await h.engine.sync();

      expect(report.pushed, 1);
      expect(report.retriesScheduled, 1);
      expect(h.server.peek('notes', 'b'), {'t': 2});
      expect(h.server.peek('notes', 'a'), isNull);
    });

    test('a child create waits for its parent when chained', () async {
      final engine = SyncEngine(
        database: h.db,
        remote: h.server,
        collections: const ['posts', 'comments'],
        clock: h.clock.call,
        chainKey: (e) => e.collection == 'comments' ? 'posts/p1' : e.toString(),
      );
      final store = OfflineStore(engine);
      addTearDown(store.close);
      h.server.failNextPush(const SyncRemoteException.http(503));
      await store.collection('posts').create('p1', {'title': 'p'});
      await store.collection('comments').create('c1', {'text': 'c'});

      final report = await engine.sync();
      expect(report.pushed, 0, reason: 'the parent is backing off');
      expect(h.server.received.map((r) => r.collection), ['posts']);

      h.clock.advance(const Duration(minutes: 1));
      await engine.sync();
      expect(h.server.received.map((r) => r.collection), [
        'posts',
        'posts',
        'comments',
      ]);
    });
  });

  test('canSync gates the whole run', () async {
    var signedIn = false;
    await swap(Harness(canSync: () async => signedIn));
    await h.notes.create('a', {'t': 1});
    expect((await h.engine.sync()).outcome, SyncOutcome.skipped);
    expect(h.server.received, isEmpty);
    signedIn = true;
    expect((await h.engine.sync()).pushed, 1);
  });

  test('events carry ids and codes, never payloads', () async {
    h.server.failNextPush(const SyncRemoteException.http(503));
    await h.notes.create('a', {'secret': 'do not log'});
    await h.engine.sync();
    expect(events.map((e) => e.toString()).join(), isNot(contains('secret')));
    expect(events.first.kind, SyncEventKind.retryScheduled);
    expect(events.first.code, 'HTTP_503');
  });
}

/// Answers the first pushes from a script, then delegates.
class _Scripted implements SyncRemote {
  _Scripted(this.inner);

  final SyncRemote inner;
  final List<PushResult> script = [];

  @override
  Future<PushResult> push(PushRequest request) async =>
      script.isEmpty ? inner.push(request) : script.removeAt(0);

  @override
  Future<PullPage> pull(PullRequest request) => inner.pull(request);
}
