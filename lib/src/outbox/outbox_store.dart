import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../clock.dart';
import '../database/sync_database.dart';
import '../json.dart';
import '../model/mutation.dart';
import '../model/queue_summary.dart';

/// Maps an entity to the key whose writes must be delivered in order.
///
/// The default is the entity itself. Map a child to its parent's key
/// (`comments/<id>` to `posts/<postId>`) when the child's create must not
/// overtake the parent's.
typedef ChainKey = String Function(EntityRef entity);

String entityChainKey(EntityRef entity) => entity.toString();

/// The durable mutation queue.
///
/// Rules this class owns:
///
/// * **Order.** Writes of one chain are delivered in queue order; only the
///   first one (the head) is eligible. If it waits for a backoff or needs
///   attention, everything behind it waits too.
/// * **Coalescing.** A new write is folded into the queue's tail for the same
///   entity while that tail is [Mutation.isUntouched] (never sent). Once a
///   delivery started, the content is frozen, because the server may already
///   have seen it under its idempotency key. [beginAttempt] is the one place
///   that freezes it, and it hands back the row it froze.
class OutboxStore {
  OutboxStore(this._db, {Clock clock = systemClock, Uuid uuid = const Uuid()})
    : _clock = clock,
      _uuid = uuid;

  final SyncDatabase _db;
  final Clock _clock;
  final Uuid _uuid;

  /// Queues a write. Returns the queued mutation, or null when the write
  /// cancelled a queued create (the server never heard of the entity).
  ///
  /// Call inside the same transaction that applies the write to the cache.
  Future<Mutation?> enqueue({
    required EntityRef entity,
    required MutationOperation operation,
    JsonMap payload = const {},
    int? baseVersion,
  }) {
    return _db.transaction(() async {
      final tail = await _tail(entity);
      if (tail != null && tail.isUntouched) {
        switch ((tail.operation, operation)) {
          case (MutationOperation.create, MutationOperation.update) ||
              (MutationOperation.update, MutationOperation.update):
            return _rewrite(tail, payload: {...tail.payload, ...payload});
          case (MutationOperation.create, MutationOperation.delete):
            await (_db.delete(
              _db.outbox,
            )..where((t) => t.id.equals(tail.id))).go();
            return null;
          case (MutationOperation.update, MutationOperation.delete):
            return _rewrite(
              tail,
              operation: MutationOperation.delete,
              payload: const {},
            );
          default:
            break;
        }
      }
      final row = await _db
          .into(_db.outbox)
          .insertReturning(
            OutboxCompanion.insert(
              collection: entity.collection,
              entityId: entity.id,
              operation: operation,
              payload: encodeJson(payload),
              state: MutationState.pending,
              createdAt: _clock(),
              idempotencyKey: Value(_uuid.v4()),
              baseVersion: Value(baseVersion),
            ),
          );
      return _toMutation(row);
    });
  }

  Future<Mutation> _rewrite(
    Mutation tail, {
    MutationOperation? operation,
    required JsonMap payload,
  }) async {
    // The content changed, so this is a new request: it gets a new key.
    final row =
        await (_db.update(
          _db.outbox,
        )..where((t) => t.id.equals(tail.id))).writeReturning(
          OutboxCompanion(
            operation: Value.absentIfNull(operation),
            payload: Value(encodeJson(payload)),
            idempotencyKey: Value(_uuid.v4()),
          ),
        );
    return _toMutation(row.single);
  }

  Future<Mutation?> _tail(EntityRef entity) async {
    final rows =
        await (_db.select(_db.outbox)
              ..where(
                (t) =>
                    t.collection.equals(entity.collection) &
                    t.entityId.equals(entity.id),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.id)])
              ..limit(1))
            .get();
    return rows.isEmpty ? null : _toMutation(rows.single);
  }

  /// Every queued write, in delivery order.
  Future<List<Mutation>> all() async {
    final rows = await (_db.select(
      _db.outbox,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    return rows.map(_toMutation).toList();
  }

  /// Queued writes of one entity, in delivery order.
  Future<List<Mutation>> forEntity(EntityRef entity) async {
    final rows =
        await (_db.select(_db.outbox)
              ..where(
                (t) =>
                    t.collection.equals(entity.collection) &
                    t.entityId.equals(entity.id),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.id)]))
            .get();
    return rows.map(_toMutation).toList();
  }

  Future<Mutation?> byId(int id) async {
    final row = await (_db.select(
      _db.outbox,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toMutation(row);
  }

  Future<bool> hasQueued(EntityRef entity) async =>
      (await forEntity(entity)).isNotEmpty;

  /// The writes that may be delivered now: the head of each chain, when it is
  /// pending and its backoff has expired.
  ///
  /// The queue is small (a person's offline edits), so this reads it whole and
  /// decides in Dart. That keeps the rules in one readable place; it would
  /// need an index and a SQL formulation if queues grew to many thousands.
  Future<List<Mutation>> dueHeads({ChainKey chainKey = entityChainKey}) async {
    final now = _clock();
    final seen = <String>{};
    final due = <Mutation>[];
    for (final m in await all()) {
      if (!seen.add(chainKey(m.entity))) continue; // Not the head.
      if (m.state != MutationState.pending) continue;
      final at = m.nextAttemptAt;
      if (at != null && at.isAfter(now)) continue;
      due.add(m);
    }
    return due;
  }

  /// When the earliest backed-off head becomes due, or null if none waits.
  Future<DateTime?> nextDueAt({ChainKey chainKey = entityChainKey}) async {
    final now = _clock();
    final seen = <String>{};
    DateTime? earliest;
    for (final m in await all()) {
      if (!seen.add(chainKey(m.entity))) continue;
      final at = m.nextAttemptAt;
      if (m.state != MutationState.pending || at == null) continue;
      if (!at.isAfter(now)) continue;
      if (earliest == null || at.isBefore(earliest)) earliest = at;
    }
    return earliest;
  }

  /// Records that delivery starts and returns the row as it is *now*.
  ///
  /// Counted before the request leaves, so a crash mid-request still counts
  /// and the content is frozen from here on. Reading and counting is one
  /// transaction, and that is what makes the freeze safe: [enqueue] folds a
  /// new edit into a row only while its attempts are zero, so a snapshot
  /// taken earlier may be stale. The caller must send the returned row, never
  /// the snapshot it picked the write from.
  ///
  /// Returns null when the write is gone (a later delete cancelled a queued
  /// create) or is no longer pending (parked meanwhile); nothing is sent then.
  Future<Mutation?> beginAttempt(int id) {
    return _db.transaction(() async {
      final row = await (_db.select(
        _db.outbox,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (row == null || row.state != MutationState.pending) return null;
      final updated =
          await (_db.update(
            _db.outbox,
          )..where((t) => t.id.equals(id))).writeReturning(
            OutboxCompanion(attempts: Value(row.attempts + 1)),
          );
      return _toMutation(updated.single);
    });
  }

  /// Takes back an attempt that never reached the server (offline, signed
  /// out): such failures must not push a write towards its retry limit.
  Future<void> refundAttempt(int id) async {
    await _db.customUpdate(
      'UPDATE outbox SET attempts = MAX(attempts - 1, 0) WHERE id = ?',
      variables: [Variable.withInt(id)],
      updates: {_db.outbox},
    );
  }

  /// The server asked to retry later: gives the attempt back (the write did
  /// not fail), counts the deferral instead and waits until [at].
  Future<void> deferAttempt(int id, DateTime at, String code) {
    return _db.transaction(() async {
      await _db.customUpdate(
        'UPDATE outbox SET attempts = MAX(attempts - 1, 0), '
        'deferrals = deferrals + 1 WHERE id = ?',
        variables: [Variable.withInt(id)],
        updates: {_db.outbox},
      );
      await scheduleRetry(id, at, code);
    });
  }

  Future<void> complete(int id) async {
    await (_db.delete(_db.outbox)..where((t) => t.id.equals(id))).go();
  }

  Future<void> scheduleRetry(int id, DateTime at, String code) async {
    await (_db.update(_db.outbox)..where((t) => t.id.equals(id))).write(
      OutboxCompanion(nextAttemptAt: Value(at), failureCode: Value(code)),
    );
  }

  /// Stops the write until [requeue] or [discard]. The payload stays.
  Future<void> park(int id, String code, {JsonMap? conflictSnapshot}) async {
    await (_db.update(_db.outbox)..where((t) => t.id.equals(id))).write(
      OutboxCompanion(
        state: const Value(MutationState.needsAttention),
        failureCode: Value(code),
        nextAttemptAt: const Value(null),
        conflictSnapshot: Value(
          conflictSnapshot == null ? null : encodeJson(conflictSnapshot),
        ),
      ),
    );
  }

  /// Puts a parked write back in line with a fresh retry budget.
  Future<void> requeue(int id) async {
    await (_db.update(_db.outbox)..where((t) => t.id.equals(id))).write(
      const OutboxCompanion(
        state: Value(MutationState.pending),
        attempts: Value(0),
        deferrals: Value(0),
        failureCode: Value(null),
        nextAttemptAt: Value(null),
        conflictSnapshot: Value(null),
      ),
    );
  }

  /// Replaces the content after a conflict. It is a different request, so it
  /// gets a new idempotency key and a fresh retry budget.
  Future<void> rebase(
    int id, {
    required JsonMap payload,
    required int? baseVersion,
    MutationOperation? operation,
  }) async {
    await (_db.update(_db.outbox)..where((t) => t.id.equals(id))).write(
      OutboxCompanion(
        operation: Value.absentIfNull(operation),
        payload: Value(encodeJson(payload)),
        baseVersion: Value(baseVersion),
        idempotencyKey: Value(_uuid.v4()),
        attempts: const Value(0),
        deferrals: const Value(0),
        state: const Value(MutationState.pending),
        failureCode: const Value(null),
        nextAttemptAt: const Value(null),
        conflictSnapshot: const Value(null),
      ),
    );
  }

  Stream<QueueSummary> watchSummary() {
    final query = _db.select(_db.outbox);
    return query.watch().map((rows) {
      var pending = 0;
      var retrying = 0;
      var attention = 0;
      for (final r in rows) {
        if (r.state == MutationState.needsAttention) {
          attention++;
        } else {
          pending++;
          if (r.attempts > 0 && r.nextAttemptAt != null) retrying++;
        }
      }
      return QueueSummary(
        pending: pending,
        retrying: retrying,
        needsAttention: attention,
      );
    });
  }

  Future<QueueSummary> summary() => watchSummary().first;

  Mutation _toMutation(OutboxRow row) => Mutation(
    id: row.id,
    collection: row.collection,
    entityId: row.entityId,
    operation: row.operation,
    payload: decodeJson(row.payload),
    idempotencyKey: row.idempotencyKey,
    baseVersion: row.baseVersion,
    attempts: row.attempts,
    deferrals: row.deferrals,
    state: row.state,
    failureCode: row.failureCode,
    nextAttemptAt: row.nextAttemptAt,
    conflictSnapshot: decodeJsonOrNull(row.conflictSnapshot),
    createdAt: row.createdAt,
  );
}
