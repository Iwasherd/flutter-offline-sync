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

  /// The run threw. Only the coordinator reports this; it also schedules a
  /// retry.
  failed,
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

/// What a [SyncEvent] reports.
enum SyncEventKind {
  /// A write was acknowledged by the server.
  delivered,

  /// The server refused a write for good; it needs attention.
  rejected,

  /// A write failed transiently and was put on a backoff.
  retryScheduled,

  /// The server asked to retry a write later.
  retryLater,

  /// A write used up its retry budget (attempts) and needs attention.
  retryLimit,

  /// A write was asked to retry later too often and needs attention.
  deferralLimit,

  /// The transport could not reach the server; the run stopped.
  offline,

  /// The server refused the session; the run stopped.
  unauthorized,

  /// A conflict was resolved by dropping the local write.
  conflictResolved,

  /// A conflict was resolved by replaying the write over the server's copy.
  conflictRebased,

  /// A conflict was left for a human.
  conflictParked,

  /// A pull page failed; the collection stays stale.
  pullFailed,

  /// A run did not start (for example, another engine holds the lease).
  skipped,

  /// A run threw. Reported by the coordinator, which then schedules a retry.
  runFailed,
}

/// A diagnostic event. Carries ids and stable codes, never payloads.
@immutable
class SyncEvent {
  const SyncEvent(this.kind, {this.collection, this.entityId, this.code});

  final SyncEventKind kind;
  final String? collection;
  final String? entityId;
  final String? code;

  @override
  String toString() => 'SyncEvent(${kind.name} $collection/$entityId $code)';
}

/// Receives [SyncEvent]s. Wire it to logging or analytics.
typedef SyncObserver = void Function(SyncEvent event);
