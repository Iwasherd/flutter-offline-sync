import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../cache/entity_store.dart';
import '../clock.dart';
import '../database/sync_database.dart';
import '../json.dart';
import '../model/mutation.dart';
import '../outbox/outbox_store.dart';
import '../policy/backoff.dart';
import '../policy/conflict.dart';
import '../policy/failure.dart';
import '../remote/remote.dart';
import 'cursor_store.dart';
import 'lease_store.dart';
import 'sync_report.dart';

/// Something that can run a sync. [SyncEngine] is the real one; triggers and
/// background handlers depend on this so they are testable without a database.
abstract interface class Syncable {
  Future<SyncReport> sync({
    Set<String>? collections,
    bool push = true,
    Duration? budget,
  });
}

/// A human's answer to a parked conflict.
enum ConflictChoice {
  /// Replay the local write over the server's copy.
  keepMine,

  /// Drop the local write and take the server's copy.
  keepTheirs,
}

enum _Stop { offline, unauthorized, budget, notAllowed, lostLease }

/// Pushes the queue, then pulls the collections.
///
/// One run = push then pull, so a pull never overwrites a write that is about
/// to be delivered, and a write is delivered against the freshest base the
/// cache knows.
///
/// Concurrency: runs are single-flight. A request that arrives while a run is
/// active is queued and merged with other waiting requests into one follow-up
/// run, so a burst of triggers costs at most two runs and none is lost. Across
/// isolates, a database lease keeps two engines from draining at once.
class SyncEngine implements Syncable {
  SyncEngine({
    required SyncDatabase database,
    required this.remote,
    required this.collections,
    this.conflictResolver = const ThreeWayMergeResolver(),
    this.classifier = const DefaultFailureClassifier(),
    RetryPolicy? retryPolicy,
    Clock clock = systemClock,
    this.canSync,
    this.chainKey = entityChainKey,
    this.maxConflictRetries = 3,
    this.leaseTtl = const Duration(seconds: 60),
    this.requestTimeout = const Duration(seconds: 30),
    this.pageSize = 100,
    this.maxPagesPerRun = 1000,
    this.observer,
    String? leaseHolder,
  }) : _db = database,
       _clock = clock,
       retryPolicy = retryPolicy ?? RetryPolicy(),
       outbox = OutboxStore(database, clock: clock),
       entities = EntityStore(database, clock: clock),
       cursors = CursorStore(database, clock: clock),
       _lease = LeaseStore(database, clock: clock),
       _holder = leaseHolder ?? const Uuid().v4();

  final SyncDatabase _db;
  final Clock _clock;
  final SyncRemote remote;

  /// The database the engine works on, for composing transactions.
  SyncDatabase get database => _db;

  /// The collections a run pulls by default.
  final List<String> collections;
  final ConflictResolver conflictResolver;
  final FailureClassifier classifier;
  final RetryPolicy retryPolicy;

  /// Gate for identity: return false while signed out. Checked before a run
  /// and between writes.
  final Future<bool> Function()? canSync;
  final ChainKey chainKey;

  /// How often one write may be rebased by the resolver within a run before it
  /// is parked, so two clients cannot ping-pong forever.
  final int maxConflictRetries;
  final Duration leaseTtl;

  /// The longest one push or pull request may take. A request that hangs
  /// (a half-open connection) would otherwise hold the lease until it
  /// expires and starve every other write. A push that times out may have
  /// reached the server, so it counts as an attempt and is retried under the
  /// same idempotency key.
  final Duration requestTimeout;
  final int pageSize;
  final int maxPagesPerRun;
  final SyncObserver? observer;

  /// The stores are internal: the public surface is [sync], [retry],
  /// [discard], [resolveConflict] and `OfflineStore`. Tests of this package
  /// reach them directly.
  @internal
  final OutboxStore outbox;
  @internal
  final EntityStore entities;
  @internal
  final CursorStore cursors;
  final LeaseStore _lease;
  final String _holder;

  final ValueNotifier<SyncPhase> _phase = ValueNotifier(SyncPhase.idle);

  /// What the engine is doing, for a status indicator.
  ValueListenable<SyncPhase> get phase => _phase;

  SyncReport? _lastReport;

  /// The report of the last finished run.
  SyncReport? get lastReport => _lastReport;

  bool _active = false;
  _Queued? _queued;

  /// Runs a sync, or joins one that is already queued behind the active run.
  ///
  /// [collections] limits the pull (null = all). [push] false makes a
  /// pull-only refresh. [budget] bounds a run that has a hard time limit, such
  /// as one started by a silent push: it stops between writes, never in the
  /// middle of one.
  @override
  Future<SyncReport> sync({
    Set<String>? collections,
    bool push = true,
    Duration? budget,
  }) {
    final request = _Request(collections, push, budget);
    if (!_active) return _start(request);
    final queued = _queued ??= _Queued();
    queued.request = queued.request == null
        ? request
        : queued.request!.merge(request);
    return queued.completer.future;
  }

  Future<SyncReport> _start(_Request request) async {
    _active = true;
    try {
      final report = await _execute(request);
      _lastReport = report;
      return report;
    } finally {
      _active = false;
      final queued = _queued;
      if (queued != null) {
        _queued = null;
        unawaited(
          _start(queued.request!).then(
            queued.completer.complete,
            onError: queued.completer.completeError,
          ),
        );
      }
    }
  }

  Future<SyncReport> _execute(_Request request) async {
    if (!await _allowed()) return const SyncReport.skipped();
    if (!await _lease.acquire(_holder, leaseTtl)) {
      _emit(SyncEventKind.skipped, null, 'LEASE_HELD');
      // The holder may be a process that was killed: its lease frees itself
      // at its expiry, so ask to be woken then instead of waiting for some
      // other trigger.
      return SyncReport(
        outcome: SyncOutcome.skipped,
        nextWakeAt: await _lease.expiresAt(),
      );
    }
    _phase.value = SyncPhase.syncing;
    final run = _Run(_clock, request.budget);
    _Stop? stop;
    try {
      if (request.push) stop = await _push(run);
      stop ??= await _pull(run, request.collections ?? collections.toSet());
    } finally {
      await _lease.release(_holder);
      _phase.value = switch (stop) {
        _Stop.offline => SyncPhase.offline,
        _Stop.unauthorized => SyncPhase.authRequired,
        _ => SyncPhase.idle,
      };
    }
    final nextWake = await outbox.nextDueAt(chainKey: chainKey);
    final outcome = switch (stop) {
      _Stop.offline => SyncOutcome.offline,
      _Stop.unauthorized => SyncOutcome.authRequired,
      _Stop.budget => SyncOutcome.budgetExhausted,
      _Stop.notAllowed || _Stop.lostLease => SyncOutcome.skipped,
      null =>
        run.retries == 0 &&
                run.parked == 0 &&
                run.pullFailures == 0 &&
                nextWake == null
            ? SyncOutcome.completed
            : SyncOutcome.partial,
    };
    return run.toReport(outcome, nextWake);
  }

  Future<bool> _allowed() async => await canSync?.call() ?? true;

  // Push.

  Future<_Stop?> _push(_Run run) async {
    final attempted = <int>{};
    final conflictRetries = <int, int>{};
    while (true) {
      final due = (await outbox.dueHeads(
        chainKey: chainKey,
      )).where((m) => !attempted.contains(m.id)).toList();
      if (due.isEmpty) return null;
      for (final mutation in due) {
        if (run.expired) return _Stop.budget;
        if (!await _allowed()) return _Stop.notAllowed;
        if (!await _lease.renew(_holder, leaseTtl)) return _Stop.lostLease;
        attempted.add(mutation.id);
        final stop = await _deliver(mutation, run, attempted, conflictRetries);
        if (stop != null) return stop;
      }
    }
  }

  Future<_Stop?> _deliver(
    Mutation snapshot,
    _Run run,
    Set<int> attempted,
    Map<int, int> conflictRetries,
  ) async {
    // Counted before the request leaves: from here the content is frozen.
    // [snapshot] may be stale (an edit can have been folded into this write
    // since the queue was read), so the request is built from the fresh row.
    final m = await outbox.beginAttempt(snapshot.id);
    if (m == null) return null;
    final attempts = m.attempts;
    final cached = await entities.get(m.entity, includeDeleted: true);
    final request = PushRequest(
      collection: m.collection,
      entityId: m.entityId,
      operation: m.operation,
      payload: m.payload,
      idempotencyKey: m.idempotencyKey,
      baseVersion: m.operation == MutationOperation.create
          ? null
          : m.baseVersion ?? cached?.version,
    );
    final PushResult result;
    try {
      result = await remote.push(request).timeout(requestTimeout);
    } on Object catch (error) {
      return _onPushError(m, attempts, error, run);
    }
    switch (result) {
      case PushApplied(:final version, :final entity):
        await _db.transaction(() async {
          await outbox.complete(m.id);
          await entities.acknowledge(
            m,
            version: version,
            serverEntity: entity,
            remaining: await outbox.forEntity(m.entity),
          );
        });
        run.pushed++;
        _emit(SyncEventKind.delivered, m);
      case final PushConflict conflict:
        await _onConflict(m, conflict, run, attempted, conflictRetries);
      case PushRejected(:final code):
        await outbox.park(m.id, code);
        run.parked++;
        _emit(SyncEventKind.rejected, m, code);
      case PushRetryLater(:final code, :final retryAfter):
        // Does not charge the retry budget, but is counted on its own so the
        // wait grows and the write is parked if the server never relents.
        final deferrals = m.deferrals + 1;
        if (deferrals >= retryPolicy.maxDeferrals) {
          await outbox.park(m.id, code);
          run.parked++;
          _emit(SyncEventKind.deferralLimit, m, code);
        } else {
          final backoff = retryPolicy.backoff.delayFor(deferrals);
          // The server's hint can lengthen the wait, never shorten the
          // schedule: a hint of one second must not become a one-second poll.
          final delay = retryAfter != null && retryAfter > backoff
              ? retryAfter
              : backoff;
          await outbox.deferAttempt(m.id, _clock().add(delay), code);
          run.retries++;
          _emit(SyncEventKind.retryLater, m, code);
        }
    }
    return null;
  }

  Future<_Stop?> _onPushError(
    Mutation m,
    int attempts,
    Object error,
    _Run run,
  ) async {
    final code = classifier.codeOf(error);
    switch (classifier.classify(error)) {
      case FailureKind.offline:
        await outbox.refundAttempt(m.id);
        _emit(SyncEventKind.offline, m, code);
        return _Stop.offline;
      case FailureKind.unauthorized:
        await outbox.refundAttempt(m.id);
        _emit(SyncEventKind.unauthorized, m, code);
        return _Stop.unauthorized;
      case FailureKind.transient:
        if (attempts >= retryPolicy.maxAttempts) {
          await outbox.park(m.id, code);
          run.parked++;
          _emit(SyncEventKind.retryLimit, m, code);
        } else {
          final delay =
              classifier.retryAfterOf(error) ??
              retryPolicy.backoff.delayFor(attempts);
          await outbox.scheduleRetry(m.id, _clock().add(delay), code);
          run.retries++;
          _emit(SyncEventKind.retryScheduled, m, code);
        }
      case FailureKind.permanent:
        await outbox.park(m.id, code);
        run.parked++;
        _emit(SyncEventKind.rejected, m, code);
    }
    return null;
  }

  // Conflicts.

  Future<void> _onConflict(
    Mutation m,
    PushConflict conflict,
    _Run run,
    Set<int> attempted,
    Map<int, int> conflictRetries,
  ) async {
    final cached = await entities.get(m.entity, includeDeleted: true);
    final resolution = conflictResolver.resolve(
      ConflictContext(
        mutation: m,
        base: cached?.base,
        local: cached?.data,
        server: conflict.serverEntity,
        serverVersion: conflict.serverVersion,
      ),
    );
    final outcome = await _settle(
      m,
      resolution,
      serverEntity: conflict.serverEntity,
      serverVersion: conflict.serverVersion,
      retriesSoFar: conflictRetries[m.id] ?? 0,
    );
    switch (outcome) {
      case _Settled.retryNow:
        conflictRetries[m.id] = (conflictRetries[m.id] ?? 0) + 1;
        attempted.remove(m.id);
        run.conflicts++;
        _emit(SyncEventKind.conflictRebased, m);
      case _Settled.done:
        run.conflicts++;
        _emit(SyncEventKind.conflictResolved, m);
      case _Settled.parked:
        run.parked++;
        _emit(SyncEventKind.conflictParked, m, 'CONFLICT');
    }
  }

  Future<_Settled> _settle(
    Mutation m,
    ConflictResolution resolution, {
    required JsonMap? serverEntity,
    required int serverVersion,
    required int retriesSoFar,
  }) async {
    switch (resolution) {
      case AcceptServer():
        await _db.transaction(() async {
          await outbox.complete(m.id);
          await entities.rebuild(
            m.entity,
            base: serverEntity,
            version: serverEntity == null ? null : serverVersion,
            queued: await outbox.forEntity(m.entity),
          );
        });
        return _Settled.done;
      case final RetryWith retry:
        if (retriesSoFar >= maxConflictRetries) {
          await outbox.park(
            m.id,
            'CONFLICT_RETRY_LIMIT',
            conflictSnapshot: _snapshot(serverVersion, serverEntity),
          );
          return _Settled.parked;
        }
        await _db.transaction(() async {
          final newOperation = retry.operation;
          await outbox.rebase(
            m.id,
            payload: retry.payload,
            baseVersion: newOperation == MutationOperation.create
                ? null
                : serverVersion,
            operation: newOperation,
          );
          // The server's copy is the new base; the queue is replayed over it.
          await entities.rebuild(
            m.entity,
            base: serverEntity,
            version: serverEntity == null ? null : serverVersion,
            queued: await outbox.forEntity(m.entity),
          );
        });
        return _Settled.retryNow;
      case Escalate():
        await outbox.park(
          m.id,
          'CONFLICT',
          conflictSnapshot: _snapshot(serverVersion, serverEntity),
        );
        return _Settled.parked;
    }
  }

  JsonMap _snapshot(int version, JsonMap? data) => {
    'version': version,
    'data': data,
  };

  // Pull.

  Future<_Stop?> _pull(_Run run, Set<String> names) async {
    for (final collection in collections.where(names.contains)) {
      for (var page = 0; page < maxPagesPerRun; page++) {
        if (run.expired) return _Stop.budget;
        if (!await _lease.renew(_holder, leaseTtl)) return _Stop.lostLease;
        final cursor = await cursors.cursorOf(collection);
        final PullPage result;
        try {
          result = await remote
              .pull(
                PullRequest(
                  collection: collection,
                  cursor: cursor,
                  limit: pageSize,
                ),
              )
              .timeout(requestTimeout);
        } on Object catch (error) {
          switch (classifier.classify(error)) {
            case FailureKind.offline:
              return _Stop.offline;
            case FailureKind.unauthorized:
              return _Stop.unauthorized;
            case FailureKind.transient || FailureKind.permanent:
              // Keep what is cached; the collection stays stale.
              run.pullFailures++;
              _emit(
                SyncEventKind.pullFailed,
                null,
                classifier.codeOf(error),
                collection,
              );
          }
          break;
        }
        final next = result.nextCursor ?? cursor;
        final applied = await _db.transaction(() async {
          final applied = await entities.applyRemotePage(
            collection,
            upserts: result.upserts,
            deletedIds: result.deletedIds,
          );
          await cursors.save(collection, next);
          return applied;
        });
        run.pulled += applied.applied;
        run.skippedDirty += applied.skippedDirty;
        // A page that does not advance the cursor would loop forever.
        if (!result.hasMore || next == cursor) break;
      }
    }
    return null;
  }

  // Decisions on parked writes.

  /// Settles a write parked as a conflict. The next [sync] delivers a
  /// `keepMine` write.
  Future<void> resolveConflict(int mutationId, ConflictChoice choice) async {
    final m = await outbox.byId(mutationId);
    if (m == null || m.state != MutationState.needsAttention) return;
    final snapshot = m.conflictSnapshot;
    if (snapshot == null) {
      throw StateError('Mutation #$mutationId is not a parked conflict');
    }
    final server = snapshot['data'] == null
        ? null
        : Map<String, Object?>.from(snapshot['data']! as Map);
    final version = snapshot['version']! as int;
    final cached = await entities.get(m.entity, includeDeleted: true);
    final resolution = switch (choice) {
      ConflictChoice.keepTheirs => const AcceptServer(),
      ConflictChoice.keepMine => const ClientWinsResolver().resolve(
        ConflictContext(
          mutation: m,
          base: cached?.base,
          local: cached?.data,
          server: server,
          serverVersion: version,
        ),
      ),
    };
    await _settle(
      m,
      resolution,
      serverEntity: server,
      serverVersion: version,
      retriesSoFar: 0,
    );
  }

  /// Gives a parked write a fresh retry budget.
  Future<void> retry(int mutationId) => outbox.requeue(mutationId);

  /// Drops a queued write and puts the entity back to what the server last
  /// confirmed (plus the entity's other queued writes).
  Future<void> discard(int mutationId) async {
    final m = await outbox.byId(mutationId);
    if (m == null) return;
    await _db.transaction(() async {
      final cached = await entities.get(m.entity, includeDeleted: true);
      await outbox.complete(m.id);
      await entities.rebuild(
        m.entity,
        base: cached?.base,
        version: cached?.version,
        queued: await outbox.forEntity(m.entity),
      );
    });
  }

  void _emit(
    SyncEventKind kind, [
    Mutation? m,
    String? code,
    String? collection,
  ]) {
    observer?.call(
      SyncEvent(
        kind,
        collection: collection ?? m?.collection,
        entityId: m?.entityId,
        code: code,
      ),
    );
  }

  /// Releases the status notifier. Does not close the database.
  void dispose() => _phase.dispose();
}

enum _Settled { done, retryNow, parked }

class _Request {
  _Request(this.collections, this.push, this.budget);

  final Set<String>? collections;
  final bool push;
  final Duration? budget;

  _Request merge(_Request other) => _Request(
    collections == null || other.collections == null
        ? null
        : {...collections!, ...other.collections!},
    push || other.push,
    budget == null || other.budget == null
        ? null
        : (budget! > other.budget! ? budget : other.budget),
  );
}

class _Queued {
  _Request? request;
  final Completer<SyncReport> completer = Completer<SyncReport>();
}

class _Run {
  _Run(Clock clock, Duration? budget)
    : _clock = clock,
      _deadline = budget == null ? null : clock().add(budget);

  final Clock _clock;
  final DateTime? _deadline;

  int pushed = 0;
  int conflicts = 0;
  int retries = 0;
  int parked = 0;
  int pulled = 0;
  int skippedDirty = 0;
  int pullFailures = 0;

  bool get expired => _deadline != null && !_clock().isBefore(_deadline);

  SyncReport toReport(SyncOutcome outcome, DateTime? nextWake) => SyncReport(
    outcome: outcome,
    pushed: pushed,
    conflictsResolved: conflicts,
    retriesScheduled: retries,
    needsAttention: parked,
    pulled: pulled,
    skippedDirty: skippedDirty,
    pullFailures: pullFailures,
    nextWakeAt: nextWake,
  );
}
