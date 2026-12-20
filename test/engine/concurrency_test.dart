import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';
import 'package:offline_sync/src/engine/lease_store.dart';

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

/// Runs [onPull] after answering a pull, to change the world mid-run.
class _Steals implements SyncRemote {
  _Steals(this.inner, this.onPull);

  final SyncRemote inner;
  final Future<void> Function() onPull;

  @override
  Future<PushResult> push(PushRequest request) => inner.push(request);

  @override
  Future<PullPage> pull(PullRequest request) async {
    final page = await inner.pull(request);
    await onPull();
    return page;
  }
}

/// Moves the fake clock on every push, as a slow network would.
class _Slow implements SyncRemote {
  _Slow(this.inner, this.clock, this.perPush);

  final SyncRemote inner;
  final FakeClock clock;
  final Duration perPush;

  @override
  Future<PushResult> push(PushRequest request) {
    clock.advance(perPush);
    return inner.push(request);
  }

  @override
  Future<PullPage> pull(PullRequest request) => inner.pull(request);
}

void main() {
  late Harness h;
  tearDown(() => h.close());

  test('concurrent requests share one follow-up run', () async {
    final base = Harness();
    final gated = _Gated(base.server);
    await base.close();
    h = Harness(remote: gated, server: base.server);
    await h.notes.create('a', {'t': 1});

    final first = h.engine.sync();
    await gated.entered.future;

    // Three more triggers arrive while the run is busy.
    final second = h.engine.sync();
    final third = h.engine.sync(push: false);
    final fourth = h.engine.sync();
    expect(identical(second, fourth), isTrue);
    expect(h.engine.phase.value, SyncPhase.syncing);

    // Work that arrives mid-run is picked up by the follow-up run.
    await h.notes.create('b', {'t': 2});
    gated.gate.complete();
    final reports = await Future.wait([first, second, third]);

    expect(
      reports[0].pushed + reports[1].pushed,
      2,
      reason: 'both writes were delivered, by the run or its follow-up',
    );
    expect(identical(await second, await fourth), isTrue);
    expect(h.server.peek('notes', 'b'), {'t': 2});
    // One run plus exactly one follow-up, not one per trigger.
    expect(h.server.pullCount, 2);
    expect(h.engine.phase.value, SyncPhase.idle);
  });

  test('a failing run does not strand the queued request', () async {
    h = Harness();
    h.server.online = false;
    final first = h.engine.sync();
    final second = h.engine.sync();
    expect((await first).outcome, SyncOutcome.offline);
    expect((await second).outcome, SyncOutcome.offline);
    // And the engine still works afterwards.
    h.server.online = true;
    expect((await h.engine.sync()).outcome, SyncOutcome.completed);
  });

  group('drain lease between isolates', () {
    test('a second engine on the same database stands aside', () async {
      final base = Harness(leaseHolder: 'app');
      final gated = _Gated(base.server);
      final background = SyncEngine(
        database: base.db,
        remote: base.server,
        collections: const ['notes'],
        clock: base.clock.call,
        leaseHolder: 'background',
      );
      h = base;
      final foreground = SyncEngine(
        database: base.db,
        remote: gated,
        collections: const ['notes'],
        clock: base.clock.call,
        leaseHolder: 'foreground',
      );
      await base.notes.create('a', {'t': 1});

      final running = foreground.sync();
      await gated.entered.future;

      final skipped = await background.sync();
      expect(skipped.outcome, SyncOutcome.skipped);
      expect(
        base.server.received,
        isEmpty,
        reason: 'nothing was delivered twice',
      );

      gated.gate.complete();
      expect((await running).pushed, 1);
      // The lease is released, so the background engine can work now.
      expect((await background.sync()).outcome, SyncOutcome.completed);
    });

    test('an expired lease can be taken over', () async {
      h = Harness();
      final lease = LeaseStore(h.db, clock: h.clock.call);
      expect(await lease.acquire('a', const Duration(seconds: 60)), isTrue);
      expect(await lease.acquire('b', const Duration(seconds: 60)), isFalse);
      expect(await lease.acquire('a', const Duration(seconds: 60)), isTrue);

      h.clock.advance(const Duration(seconds: 61));
      expect(
        await lease.renew('a', const Duration(seconds: 60)),
        isTrue,
        reason: 'nobody took it, so the holder can still renew',
      );
      h.clock.advance(const Duration(seconds: 61));
      expect(await lease.acquire('b', const Duration(seconds: 60)), isTrue);
      expect(
        await lease.renew('a', const Duration(seconds: 60)),
        isFalse,
        reason: 'a holder that lost the lease must stop',
      );
    });

    test('a run that lost its lease stops before the next page', () async {
      final base = Harness();
      h = base;
      final thief = LeaseStore(base.db, clock: base.clock.call);
      final remote = _Steals(base.server, () async {
        base.clock.advance(const Duration(seconds: 61));
        await thief.acquire('thief', const Duration(seconds: 60));
      });
      final engine = SyncEngine(
        database: base.db,
        remote: remote,
        collections: const ['notes'],
        pageSize: 1,
        clock: base.clock.call,
      );
      base.server.seed('notes', 'a', {'t': 1});
      base.server.seed('notes', 'b', {'t': 2});

      final report = await engine.sync();
      expect(report.outcome, SyncOutcome.skipped);
      expect(base.server.pullCount, 1, reason: 'the second page never ran');
    });

    test('a run killed mid-way does not block the next one forever', () async {
      h = Harness();
      final lease = LeaseStore(h.db, clock: h.clock.call);
      await lease.acquire('crashed', const Duration(seconds: 60));
      await h.notes.create('a', {'t': 1});

      expect((await h.engine.sync()).outcome, SyncOutcome.skipped);
      h.clock.advance(const Duration(seconds: 61));
      expect((await h.engine.sync()).pushed, 1);
    });
  });

  group('time budget', () {
    test('stops between writes, never in the middle of one', () async {
      final clock = FakeClock();
      final base = Harness(clock: clock);
      final slow = _Slow(base.server, clock, const Duration(seconds: 5));
      await base.close();
      h = Harness(clock: clock, remote: slow, server: base.server);
      for (final id in ['a', 'b', 'c', 'd']) {
        await h.notes.create(id, {'t': id});
      }

      final report = await h.engine.sync(budget: const Duration(seconds: 8));

      expect(report.outcome, SyncOutcome.budgetExhausted);
      expect(
        report.pushed,
        2,
        reason: 'the budget ran out after the second push, before the third',
      );
      expect(await h.engine.outbox.all(), hasLength(2));
      expect(h.server.pullCount, 0, reason: 'no pull after the budget');

      final rest = await h.engine.sync();
      expect(rest.pushed, 2);
    });

    test('a zero budget does nothing', () async {
      h = Harness();
      await h.notes.create('a', {'t': 1});
      final report = await h.engine.sync(budget: Duration.zero);
      expect(report.outcome, SyncOutcome.budgetExhausted);
      expect(h.server.received, isEmpty);
    });
  });

  test('the phase is syncing only while a run is active', () async {
    h = Harness();
    final phases = <SyncPhase>[];
    h.engine.phase.addListener(() => phases.add(h.engine.phase.value));
    await h.engine.sync();
    expect(phases, [SyncPhase.syncing, SyncPhase.idle]);
  });
}
