import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';
import 'package:offline_sync/src/engine/lease_store.dart';
import 'package:offline_sync/testing.dart';

import '../support/harness.dart';

/// Answers every push from a script of results, then repeats the last one.
class _Always implements SyncRemote {
  _Always(this.inner, this.result);

  final SyncRemote inner;
  final PushResult result;
  int pushes = 0;

  @override
  Future<PushResult> push(PushRequest request) async {
    pushes++;
    return result;
  }

  @override
  Future<PullPage> pull(PullRequest request) => inner.pull(request);
}

/// Never answers a push (a half-open connection) or a pull.
class _Hangs implements SyncRemote {
  _Hangs({this.pushes = true, this.pulls = true, this.inner});

  final bool pushes;
  final bool pulls;
  final SyncRemote? inner;

  @override
  Future<PushResult> push(PushRequest request) =>
      pushes ? Completer<PushResult>().future : inner!.push(request);

  @override
  Future<PullPage> pull(PullRequest request) =>
      pulls ? Completer<PullPage>().future : inner!.pull(request);
}

/// The server applies the write, then the process dies before the answer.
class _DiesAfterApply implements SyncRemote {
  _DiesAfterApply(this.inner);

  final SyncRemote inner;
  final Completer<void> applied = Completer<void>();

  @override
  Future<PushResult> push(PushRequest request) async {
    await inner.push(request);
    applied.complete();
    return Completer<PushResult>().future;
  }

  @override
  Future<PullPage> pull(PullRequest request) => inner.pull(request);
}

void main() {
  Harness? h;
  tearDown(() async => h?.close());

  Future<Mutation> only() async => (await h!.engine.outbox.all()).single;

  group('"retry later" is bounded', () {
    Future<Harness> start(PushResult answer, {int maxDeferrals = 4}) async {
      final base = Harness();
      final remote = _Always(base.server, answer);
      await base.close();
      return h = Harness(
        remote: remote,
        server: base.server,
        retry: RetryPolicy(
          maxDeferrals: maxDeferrals,
          backoff: Backoff(jitterRatio: 0),
        ),
      );
    }

    test('the wait grows with each answer', () async {
      await start(const PushRetryLater('MIGRATION_PENDING'), maxDeferrals: 10);
      await h!.notes.create('a', {'t': 1});
      final waits = <Duration>[];
      for (var i = 0; i < 4; i++) {
        await h!.engine.sync();
        final m = await only();
        waits.add(m.nextAttemptAt!.difference(h!.clock()));
        h!.clock.advance(const Duration(hours: 1));
      }
      expect(waits, [
        const Duration(seconds: 2),
        const Duration(seconds: 4),
        const Duration(seconds: 8),
        const Duration(seconds: 16),
      ]);
      final m = await only();
      expect(m.deferrals, 4);
      expect(m.attempts, 0, reason: 'the retry budget is untouched');
    });

    test('a server hint lengthens the wait but never shortens it', () async {
      await start(
        const PushRetryLater('BUSY', retryAfter: Duration(seconds: 1)),
      );
      await h!.notes.create('a', {'t': 1});
      await h!.engine.sync();
      expect(
        (await only()).nextAttemptAt!.difference(h!.clock()),
        const Duration(seconds: 2),
        reason: 'a one-second hint must not become a one-second poll',
      );

      await h!.close();
      await start(
        const PushRetryLater('BUSY', retryAfter: Duration(seconds: 60)),
      );
      await h!.notes.create('a', {'t': 1});
      await h!.engine.sync();
      expect(
        (await only()).nextAttemptAt!.difference(h!.clock()),
        const Duration(seconds: 60),
      );
    });

    test('a server that never relents parks the write', () async {
      final events = <SyncEvent>[];
      final base = Harness();
      final remote = _Always(
        base.server,
        const PushRetryLater('MIGRATION_PENDING'),
      );
      await base.close();
      h = Harness(
        remote: remote,
        server: base.server,
        observer: events.add,
        retry: RetryPolicy(maxDeferrals: 3, backoff: Backoff(jitterRatio: 0)),
      );
      await h!.notes.create('a', {'t': 1});

      for (var i = 0; i < 2; i++) {
        await h!.engine.sync();
        h!.clock.advance(const Duration(hours: 1));
      }
      expect((await only()).state, MutationState.pending);

      final report = await h!.engine.sync();
      final m = await only();
      expect(m.state, MutationState.needsAttention);
      expect(m.failureCode, 'MIGRATION_PENDING');
      expect(m.payload, {'t': 1}, reason: 'parked, never dropped');
      expect(report.needsAttention, 1);
      expect(events.last.kind, SyncEventKind.deferralLimit);
      expect(remote.pushes, 3);

      h!.clock.advance(const Duration(hours: 1));
      await h!.engine.sync();
      expect(remote.pushes, 3, reason: 'a parked write is not polled');
    });

    test('a manual retry starts the count over', () async {
      await start(const PushRetryLater('X'), maxDeferrals: 2);
      await h!.notes.create('a', {'t': 1});
      await h!.engine.sync();
      h!.clock.advance(const Duration(hours: 1));
      await h!.engine.sync();
      expect((await only()).state, MutationState.needsAttention);

      await h!.engine.retry((await only()).id);
      final m = await only();
      expect(m.deferrals, 0);
      expect(m.state, MutationState.pending);
    });
  });

  group('a lease left by a killed process', () {
    test('the skipped report says when to try again', () async {
      h = Harness();
      final lease = LeaseStore(h!.db, clock: h!.clock.call);
      await lease.acquire('crashed', const Duration(seconds: 60));
      await h!.notes.create('a', {'t': 1});

      final report = await h!.engine.sync();
      expect(report.outcome, SyncOutcome.skipped);
      expect(report.nextWakeAt, h!.clock().add(const Duration(seconds: 60)));

      h!.clock.advance(report.nextWakeAt!.difference(h!.clock()));
      expect(
        (await h!.engine.sync()).outcome,
        SyncOutcome.completed,
        reason: 'at the expiry the lease is free',
      );
    });

    test('no lease, no wake', () async {
      h = Harness(canSync: () async => false);
      expect((await h!.engine.sync()).nextWakeAt, isNull);
    });
  });

  group('per-request timeout', () {
    test(
      'a push that hangs is a transient failure, and the run ends',
      () async {
        final base = Harness();
        await base.close();
        h = Harness(
          remote: _Hangs(pulls: false, inner: base.server),
          server: base.server,
          requestTimeout: const Duration(milliseconds: 50),
        );
        await h!.notes.create('a', {'t': 1});

        final report = await h!.engine.sync();
        expect(report.outcome, SyncOutcome.partial);
        expect(report.retriesScheduled, 1);
        final m = await only();
        expect(m.attempts, 1, reason: 'it may have reached the server');
        expect(m.failureCode, 'TIMEOUT');
        expect(m.nextAttemptAt, isNotNull);
        expect(h!.engine.phase.value, SyncPhase.idle);

        // The lease was released: another engine can run at once.
        final other = LeaseStore(h!.db, clock: h!.clock.call);
        expect(
          await other.acquire('other', const Duration(seconds: 60)),
          isTrue,
        );
      },
    );

    test('a pull that hangs fails that collection, not the run', () async {
      final base = Harness();
      await base.close();
      h = Harness(
        remote: _Hangs(pushes: false, inner: base.server),
        server: base.server,
        requestTimeout: const Duration(milliseconds: 50),
      );
      await h!.notes.create('a', {'t': 1});

      final report = await h!.engine.sync();
      expect(report.pushed, 1);
      expect(report.pullFailures, 1);
      expect(report.outcome, SyncOutcome.partial);
    });
  });

  group('a process killed mid-sync (file database)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('offline_sync_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('the write is replayed once under its own key', () async {
      final file = File('${dir.path}/sync.db');
      final clock = FakeClock();
      final server = InMemoryServer();

      // Process 1: the server applies the write, then the process dies
      // before the answer arrives. The engine never gets to clean up.
      final dying = _DiesAfterApply(server);
      final first = Harness(
        database: SyncDatabase(NativeDatabase(file)),
        remote: dying,
        server: server,
        clock: clock,
        leaseHolder: 'process-1',
        requestTimeout: const Duration(hours: 1),
      );
      await first.notes.create('a', {'t': 1});
      final key = (await first.engine.outbox.all()).single.idempotencyKey;
      unawaited(first.engine.sync());
      await dying.applied.future;
      await first.db.close(); // The "kill".
      expect(server.applyCount, 1);

      // Process 2 opens the same file. The dead holder's lease still stands.
      h = Harness(
        database: SyncDatabase(NativeDatabase(file)),
        server: server,
        clock: clock,
        leaseHolder: 'process-2',
      );
      final survivor = await only();
      expect(survivor.attempts, 1, reason: 'the started attempt was durable');
      expect(survivor.idempotencyKey, key);
      expect((await h!.notes.get('a'))!.dirty, isTrue);

      final blocked = await h!.engine.sync();
      expect(blocked.outcome, SyncOutcome.skipped);
      expect(blocked.nextWakeAt, isNotNull, reason: 'told when to come back');
      expect(server.received, hasLength(1));

      // At the expiry the new process takes over and replays the write.
      clock.advance(blocked.nextWakeAt!.difference(clock()));
      final report = await h!.engine.sync();
      expect(report.outcome, SyncOutcome.completed);
      expect(report.pushed, 1);
      expect(server.received.last.idempotencyKey, key);
      expect(server.applyCount, 1, reason: 'applied once, not twice');
      expect(await h!.engine.outbox.all(), isEmpty);
      expect((await h!.notes.get('a'))!.dirty, isFalse);
    });
  });
}
