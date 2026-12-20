import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import '../clock.dart';
import '../engine/sync_engine.dart';
import '../engine/sync_report.dart';
import '../policy/backoff.dart';
import 'connectivity.dart';

/// Why a sync was requested.
enum SyncTrigger {
  startup,
  reconnect,
  resume,
  localChange,
  wakeUp,
  manual,
  silentPush,
}

/// Decides *when* to sync; the engine decides *what* to do.
///
/// Triggers:
///
/// * start: one sync if online;
/// * connectivity back: sync at once, and reset the offline probe;
/// * app resumed: sync, throttled so flipping between apps does not hammer
///   the server;
/// * local write: sync after a short debounce, so a burst of edits is one run;
/// * wake-up timer: the engine reports when the earliest backoff expires. The
///   timer is what actually retries a failed write while the app sits idle;
/// * offline probe: when the transport says offline although the OS says
///   online (a captive portal), probe again on a growing delay;
/// * failed run: an exception from the engine is reported to [observer] and
///   the run is retried on a growing delay, never left to die silently.
///
/// All requests go through [Syncable.sync], which coalesces concurrent calls,
/// so the coordinator never needs its own locking.
class SyncCoordinator {
  SyncCoordinator({
    required Syncable engine,
    this.connectivity,
    this.lifecycle,
    this.localChanges,
    this.localChangeDebounce = const Duration(milliseconds: 400),
    this.resumeThrottle = const Duration(seconds: 30),
    Backoff? offlineProbe,
    Backoff? failureRetry,
    this.observer,
    Clock clock = systemClock,
    void Function(SyncTrigger trigger, SyncReport report)? onRun,
  }) : _engine = engine,
       _clock = clock,
       _onRun = onRun,
       _failureRetry =
           failureRetry ??
           Backoff(
             initial: const Duration(seconds: 5),
             max: const Duration(minutes: 5),
           ),
       _probe =
           offlineProbe ??
           Backoff(
             initial: const Duration(seconds: 15),
             max: const Duration(minutes: 5),
           );

  final Syncable _engine;
  final ConnectivitySource? connectivity;
  final Stream<AppLifecycleState>? lifecycle;
  final Stream<void>? localChanges;
  final Duration localChangeDebounce;
  final Duration resumeThrottle;
  final Backoff _probe;
  final Backoff _failureRetry;

  /// Told about a run that threw ([SyncEventKind.runFailed]).
  final SyncObserver? observer;
  final Clock _clock;
  final void Function(SyncTrigger, SyncReport)? _onRun;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  Timer? _debounce;
  Timer? _wake;
  bool _online = true;
  bool _started = false;
  bool _authBlocked = false;
  int _probeAttempts = 0;
  int _failedRuns = 0;
  DateTime? _lastRunAt;

  bool get isOnline => _online;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    final source = connectivity;
    if (source != null) {
      _online = await source.isOnline;
      _subscriptions.add(source.onChanged.listen(_onConnectivity));
    }
    final lifecycle = this.lifecycle;
    if (lifecycle != null) {
      _subscriptions.add(lifecycle.listen(_onLifecycle));
    }
    final changes = localChanges;
    if (changes != null) _subscriptions.add(changes.listen((_) => _onLocal()));
    if (_online) unawaited(_run(SyncTrigger.startup));
  }

  /// Runs a sync now, whatever the connectivity hint says. Returns its report.
  Future<SyncReport> syncNow({SyncTrigger trigger = SyncTrigger.manual}) =>
      _run(trigger);

  /// Call after sign-in: syncing was paused when the server refused the
  /// session.
  void notifyAuthenticated() {
    _authBlocked = false;
    _request(SyncTrigger.manual);
  }

  void _onConnectivity(bool online) {
    final wasOnline = _online;
    _online = online;
    if (!online) {
      _wake?.cancel();
      _debounce?.cancel();
      return;
    }
    if (!wasOnline) {
      _probeAttempts = 0;
      _request(SyncTrigger.reconnect);
    }
  }

  void _onLifecycle(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final last = _lastRunAt;
    if (last != null && _clock().difference(last) < resumeThrottle) return;
    _request(SyncTrigger.resume);
  }

  void _onLocal() {
    _debounce?.cancel();
    _debounce = Timer(localChangeDebounce, () {
      _request(SyncTrigger.localChange);
    });
  }

  void _request(SyncTrigger trigger) {
    if (!_started || !_online || _authBlocked) return;
    unawaited(_run(trigger));
  }

  Future<SyncReport> _run(SyncTrigger trigger) async {
    _wake?.cancel();
    SyncReport report;
    try {
      report = await _engine.sync();
      _failedRuns = 0;
    } on Object catch (error) {
      // Runs are started with `unawaited`, so a throw here would be an
      // uncaught async error and, worse, nothing would ever run again until
      // some other trigger happened to fire. Report it and retry on a
      // growing delay instead.
      _failedRuns++;
      observer?.call(
        SyncEvent(SyncEventKind.runFailed, code: error.runtimeType.toString()),
      );
      report = const SyncReport(outcome: SyncOutcome.failed);
    }
    _lastRunAt = _clock();
    _onRun?.call(trigger, report);
    _schedule(report);
    return report;
  }

  void _schedule(SyncReport report) {
    if (!_started) return;
    switch (report.outcome) {
      case SyncOutcome.authRequired:
        _authBlocked = true;
        return;
      case SyncOutcome.failed:
        _arm(_failureRetry.delayFor(_failedRuns));
        return;
      case SyncOutcome.offline:
        // The OS says online but the server is unreachable: probe, slowly.
        _probeAttempts++;
        _arm(_probe.delayFor(_probeAttempts));
        return;
      case SyncOutcome.completed ||
          SyncOutcome.partial ||
          SyncOutcome.budgetExhausted ||
          SyncOutcome.skipped:
        _probeAttempts = 0;
        final at = report.nextWakeAt;
        if (at != null) _arm(at.difference(_clock()));
    }
  }

  void _arm(Duration delay) {
    _wake?.cancel();
    _wake = Timer(delay.isNegative ? Duration.zero : delay, () {
      _request(SyncTrigger.wakeUp);
    });
  }

  Future<void> dispose() async {
    _started = false;
    _debounce?.cancel();
    _wake?.cancel();
    for (final s in _subscriptions) {
      await s.cancel();
    }
    _subscriptions.clear();
  }
}
