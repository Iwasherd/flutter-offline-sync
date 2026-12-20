import 'package:meta/meta.dart';

/// How a sync run ended.
enum SyncOutcome {
  /// Everything that was due was delivered and every collection pulled.
  completed,

  /// Some writes wait for a backoff or need attention, or a pull failed.
  partial,

  /// The transport could not reach the server. Wait for connectivity.
  offline,

  /// The session is invalid. Wait for the user to sign in.
  authRequired,

  /// The time budget ran out first (background runs are short).
  budgetExhausted,

  /// Another run holds the lease, or syncing is not allowed right now.
  skipped,
}

/// What a sync run did.
@immutable
class SyncReport {
  const SyncReport({
    required this.outcome,
    this.pushed = 0,
    this.conflictsResolved = 0,
    this.retriesScheduled = 0,
    this.needsAttention = 0,
    this.pulled = 0,
    this.skippedDirty = 0,
    this.pullFailures = 0,
    this.nextWakeAt,
  });

  const SyncReport.skipped() : this(outcome: SyncOutcome.skipped);

  final SyncOutcome outcome;

  /// Writes delivered and acknowledged.
  final int pushed;

  /// Conflicts the resolver settled without a human.
  final int conflictsResolved;

  /// Writes that failed transiently and were put on a backoff.
  final int retriesScheduled;

  /// Writes this run moved to "needs attention".
  final int needsAttention;

  /// Entities written to the cache by pulls.
  final int pulled;

  /// Pulled entities not applied because of queued local writes.
  final int skippedDirty;
  final int pullFailures;

  /// When the engine wants to run again on its own (earliest backoff expiry).
  final DateTime? nextWakeAt;

  bool get isClean => outcome == SyncOutcome.completed;

  SyncReport copyWith({SyncOutcome? outcome, DateTime? nextWakeAt}) =>
      SyncReport(
        outcome: outcome ?? this.outcome,
        pushed: pushed,
        conflictsResolved: conflictsResolved,
        retriesScheduled: retriesScheduled,
        needsAttention: needsAttention,
        pulled: pulled,
        skippedDirty: skippedDirty,
        pullFailures: pullFailures,
        nextWakeAt: nextWakeAt ?? this.nextWakeAt,
      );

  @override
  String toString() =>
      'SyncReport(${outcome.name}, pushed: $pushed, pulled: $pulled, '
      'conflicts: $conflictsResolved, retries: $retriesScheduled, '
      'attention: $needsAttention)';
}

/// What the engine is doing right now, for a status indicator.
enum SyncPhase { idle, syncing, offline, authRequired }

/// A diagnostic event. Carries ids and stable codes, never payloads.
@immutable
class SyncEvent {
  const SyncEvent(this.kind, {this.collection, this.entityId, this.code});

  final String kind;
  final String? collection;
  final String? entityId;
  final String? code;

  @override
  String toString() => 'SyncEvent($kind $collection/$entityId $code)';
}

/// Receives [SyncEvent]s. Wire it to logging or analytics.
typedef SyncObserver = void Function(SyncEvent event);
