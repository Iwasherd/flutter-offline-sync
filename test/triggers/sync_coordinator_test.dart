import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';

class _FakeSyncable implements Syncable {
  final List<SyncReport> script = [];
  int calls = 0;

  /// The next this many runs throw instead of returning a report.
  int failures = 0;

  @override
  Future<SyncReport> sync({
    Set<String>? collections,
    bool push = true,
    Duration? budget,
  }) async {
    calls++;
    if (failures > 0) {
      failures--;
      throw StateError('boom');
    }
    return script.isEmpty
        ? const SyncReport(outcome: SyncOutcome.completed)
        : script.removeAt(0);
  }
}

class _Rig {
  _Rig(this.async, {bool online = true})
    : connectivity = ManualConnectivitySource(online: online) {
    final clock = async.getClock(DateTime.utc(2026, 1, 1));
    now = clock.now;
    coordinator = SyncCoordinator(
      engine: engine,
      connectivity: connectivity,
      lifecycle: lifecycle.stream,
      localChanges: local.stream,
      offlineProbe: Backoff(
        initial: const Duration(seconds: 15),
        max: const Duration(minutes: 2),
        jitterRatio: 0,
      ),
      failureRetry: Backoff(
        initial: const Duration(seconds: 5),
        max: const Duration(minutes: 1),
        jitterRatio: 0,
      ),
      observer: events.add,
      clock: now,
      onRun: (trigger, _) => triggers.add(trigger),
    );
  }

  final FakeAsync async;
  final _FakeSyncable engine = _FakeSyncable();
  final ManualConnectivitySource connectivity;
  final StreamController<AppLifecycleState> lifecycle =
      StreamController<AppLifecycleState>.broadcast();
  final StreamController<void> local = StreamController<void>.broadcast();
  final List<SyncTrigger> triggers = [];
  final List<SyncEvent> events = [];
  late final DateTime Function() now;
  late final SyncCoordinator coordinator;

  void start() {
    coordinator.start();
    async.flushMicrotasks();
  }

  void elapse(Duration d) {
    async.elapse(d);
    async.flushMicrotasks();
  }
}

void main() {
  test('syncs once at start when online', () {
    fakeAsync((async) {
      final rig = _Rig(async)..start();
      expect(rig.triggers, [SyncTrigger.startup]);
    });
  });

  test('does not sync at start while offline, but does on reconnect', () {
    fakeAsync((async) {
      final rig = _Rig(async, online: false)..start();
      expect(rig.engine.calls, 0);
      rig.connectivity.online = true;
      async.flushMicrotasks();
      expect(rig.triggers, [SyncTrigger.reconnect]);
    });
  });

  test('a burst of local writes is one debounced sync', () {
    fakeAsync((async) {
      final rig = _Rig(async)..start();
      rig.local
        ..add(null)
        ..add(null);
      rig.elapse(const Duration(milliseconds: 200));
      rig.local.add(null);
      rig.elapse(const Duration(milliseconds: 399));
      expect(rig.engine.calls, 1, reason: 'only the startup run so far');
      rig.elapse(const Duration(milliseconds: 2));
      expect(rig.triggers, [SyncTrigger.startup, SyncTrigger.localChange]);
    });
  });

  test('local writes while offline wait for the reconnect', () {
    fakeAsync((async) {
      final rig = _Rig(async, online: false)..start();
      rig.local.add(null);
      rig.elapse(const Duration(seconds: 5));
      expect(rig.engine.calls, 0);
      rig.connectivity.online = true;
      async.flushMicrotasks();
      expect(rig.engine.calls, 1);
    });
  });

  test('resume syncs, but not more often than the throttle', () {
    fakeAsync((async) {
      final rig = _Rig(async)..start();
      rig.lifecycle.add(AppLifecycleState.resumed);
      rig.elapse(Duration.zero);
      expect(rig.engine.calls, 1, reason: 'just synced at start: throttled');

      rig.elapse(const Duration(seconds: 31));
      rig.lifecycle.add(AppLifecycleState.paused);
      rig.lifecycle.add(AppLifecycleState.resumed);
      rig.elapse(Duration.zero);
      expect(rig.triggers.last, SyncTrigger.resume);
      expect(rig.engine.calls, 2);
    });
  });

  test('wakes up by itself when a backoff expires', () {
    fakeAsync((async) {
      final rig = _Rig(async);
      rig.engine.script.add(
        SyncReport(
          outcome: SyncOutcome.partial,
          nextWakeAt: rig.now().add(const Duration(seconds: 10)),
        ),
      );
      rig.start();
      expect(rig.engine.calls, 1);
      rig.elapse(const Duration(seconds: 8));
      expect(rig.engine.calls, 1);
      rig.elapse(const Duration(seconds: 2));
      expect(rig.triggers, [SyncTrigger.startup, SyncTrigger.wakeUp]);
    });
  });

  test('probes with growing delays when the transport says offline', () {
    fakeAsync((async) {
      final rig = _Rig(async);
      rig.engine.script.addAll(
        List.filled(4, const SyncReport(outcome: SyncOutcome.offline)),
      );
      rig.start();
      expect(rig.engine.calls, 1);
      rig.elapse(const Duration(seconds: 15)); // First probe: 15 s.
      expect(rig.engine.calls, 2);
      rig.elapse(const Duration(seconds: 29));
      expect(rig.engine.calls, 2);
      rig.elapse(const Duration(seconds: 1)); // Second: 30 s.
      expect(rig.engine.calls, 3);
      rig.elapse(const Duration(seconds: 60)); // Third: 60 s.
      expect(rig.engine.calls, 4);
      rig.elapse(const Duration(seconds: 120)); // Capped at 120 s.
      expect(rig.engine.calls, 5);
    });
  });

  test('going offline cancels the pending wake-up', () {
    fakeAsync((async) {
      final rig = _Rig(async);
      rig.engine.script.add(
        SyncReport(
          outcome: SyncOutcome.partial,
          nextWakeAt: rig.now().add(const Duration(seconds: 10)),
        ),
      );
      rig.start();
      rig.connectivity.online = false;
      rig.elapse(const Duration(minutes: 5));
      expect(rig.engine.calls, 1);
    });
  });

  test('stops until sign-in after the server refuses the session', () {
    fakeAsync((async) {
      final rig = _Rig(async);
      rig.engine.script.add(
        const SyncReport(outcome: SyncOutcome.authRequired),
      );
      rig.start();
      rig.local.add(null);
      rig.lifecycle.add(AppLifecycleState.resumed);
      rig.elapse(const Duration(minutes: 5));
      expect(rig.engine.calls, 1);

      rig.coordinator.notifyAuthenticated();
      async.flushMicrotasks();
      expect(rig.engine.calls, 2);
    });
  });

  test('syncNow works even if the connectivity hint says offline', () {
    fakeAsync((async) {
      final rig = _Rig(async, online: false)..start();
      rig.coordinator.syncNow();
      async.flushMicrotasks();
      expect(rig.triggers, [SyncTrigger.manual]);
    });
  });

  group('a run that throws', () {
    test('is reported, retried on a growing delay, and then recovers', () {
      fakeAsync((async) {
        final rig = _Rig(async);
        rig.engine.failures = 2;
        rig.start();
        expect(rig.engine.calls, 1);
        expect(rig.events.map((e) => e.kind), [SyncEventKind.runFailed]);
        expect(rig.events.single.code, 'StateError');

        rig.elapse(const Duration(seconds: 4));
        expect(rig.engine.calls, 1, reason: 'first retry waits 5 s');
        rig.elapse(const Duration(seconds: 2));
        expect(rig.engine.calls, 2);
        rig.elapse(const Duration(seconds: 8));
        expect(rig.engine.calls, 2, reason: 'second retry waits 10 s');
        rig.elapse(const Duration(seconds: 3));
        expect(rig.engine.calls, 3);
        expect(rig.events, hasLength(2));

        rig.elapse(const Duration(minutes: 5));
        expect(rig.engine.calls, 3, reason: 'a clean run stops the retries');
      });
    });

    test('syncNow returns a failed report instead of throwing', () {
      fakeAsync((async) {
        final rig = _Rig(async, online: false)..start();
        rig.engine.failures = 1;
        SyncReport? report;
        rig.coordinator.syncNow().then((r) => report = r);
        async.flushMicrotasks();
        expect(report?.outcome, SyncOutcome.failed);
      });
    });
  });

  test('a skipped run wakes the coordinator at the lease expiry', () {
    fakeAsync((async) {
      final rig = _Rig(async);
      final expiry = rig.async
          .getClock(DateTime.utc(2026, 1, 1))
          .now()
          .add(const Duration(seconds: 40));
      rig.engine.script.add(
        SyncReport(outcome: SyncOutcome.skipped, nextWakeAt: expiry),
      );
      rig.start();
      expect(rig.engine.calls, 1);
      rig.elapse(const Duration(seconds: 39));
      expect(rig.engine.calls, 1);
      rig.elapse(const Duration(seconds: 2));
      expect(rig.triggers, [SyncTrigger.startup, SyncTrigger.wakeUp]);
    });
  });

  test('dispose stops all triggers', () {
    fakeAsync((async) {
      final rig = _Rig(async)..start();
      rig.coordinator.dispose();
      async.flushMicrotasks();
      rig.local.add(null);
      rig.lifecycle.add(AppLifecycleState.resumed);
      rig.connectivity.online = false;
      rig.connectivity.online = true;
      rig.elapse(const Duration(minutes: 5));
      expect(rig.engine.calls, 1);
    });
  });
}
