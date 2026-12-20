import 'package:meta/meta.dart';

/// What a queued write does to an entity.
enum MutationOperation {
  /// The entity does not exist on the server yet. The payload is the full
  /// entity.
  create,

  /// The payload is a patch: only the fields that changed.
  update,

  /// The entity is removed. The payload is empty.
  delete,
}

/// Where a queued write is in its life.
enum MutationState {
  /// Waiting for delivery (or for its backoff to expire).
  pending,

  /// Delivery cannot continue without a decision: the server rejected the
  /// write, retries ran out, or a conflict needs a human. The payload is kept
  /// and the entity's later writes stay queued behind it.
  needsAttention,
}

/// A durable, not yet delivered write, as stored in the outbox.
@immutable
class Mutation {
  const Mutation({
    required this.id,
    required this.collection,
    required this.entityId,
    required this.operation,
    required this.payload,
    required this.idempotencyKey,
    required this.attempts,
    required this.state,
    required this.createdAt,
    this.deferrals = 0,
    this.baseVersion,
    this.failureCode,
    this.nextAttemptAt,
    this.conflictSnapshot,
  });

  /// Queue position; also the delivery order.
  final int id;
  final String collection;
  final String entityId;
  final MutationOperation operation;
  final Map<String, Object?> payload;

  /// Stable across retries; sent with every delivery attempt so the server can
  /// de-duplicate a write whose response was lost. A mutation whose content
  /// changes (a conflict rebase) gets a new key.
  final String idempotencyKey;

  /// An explicit server version to send as the precondition, set when a
  /// conflict rebased the write. Null means "the version the cache knows when
  /// the write is sent", which is what a normal write uses.
  final int? baseVersion;

  /// How many times delivery was started. A mutation with `attempts > 0` may
  /// already have reached the server, so its content is frozen.
  final int attempts;

  /// How many times the server answered "retry later" (see
  /// `PushRetryLater`). Not part of [attempts].
  final int deferrals;
  final MutationState state;

  /// Stable, payload-free reason for [MutationState.needsAttention].
  final String? failureCode;

  /// Earliest time the next delivery may start (backoff). Null means now.
  final DateTime? nextAttemptAt;

  /// The server's copy at the time of an unresolved conflict, as
  /// `{"version": n, "data": {...} | null}`. Lets a UI show both sides.
  final Map<String, Object?>? conflictSnapshot;
  final DateTime createdAt;

  /// Identifies the entity this write belongs to.
  EntityRef get entity => EntityRef(collection, entityId);

  /// Whether the content may still be edited in place (coalesced).
  bool get isUntouched =>
      state == MutationState.pending && attempts == 0 && nextAttemptAt == null;

  @override
  String toString() =>
      'Mutation(#$id ${operation.name} $collection/$entityId, '
      'attempts: $attempts, state: ${state.name})';
}

/// A (collection, id) pair.
@immutable
class EntityRef {
  const EntityRef(this.collection, this.id);

  final String collection;
  final String id;

  @override
  bool operator ==(Object other) =>
      other is EntityRef && other.collection == collection && other.id == id;

  @override
  int get hashCode => Object.hash(collection, id);

  @override
  String toString() => '$collection/$id';
}
