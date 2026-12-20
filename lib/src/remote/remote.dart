import 'package:meta/meta.dart';

import '../json.dart';
import '../model/mutation.dart';

/// One write, as handed to the transport.
@immutable
class PushRequest {
  const PushRequest({
    required this.collection,
    required this.entityId,
    required this.operation,
    required this.payload,
    required this.idempotencyKey,
    this.baseVersion,
  });

  final String collection;
  final String entityId;
  final MutationOperation operation;

  /// The entity for a create, a patch for an update, empty for a delete.
  final JsonMap payload;

  /// Send as an `Idempotency-Key` header (or the transport's equivalent). The
  /// server must answer a repeated key with the original outcome and apply
  /// the write once.
  final String idempotencyKey;

  /// The version the client based the write on (an `If-Match` precondition).
  /// Null for a create.
  final int? baseVersion;
}

/// How the server answered a write. Transport failures are not results: the
/// transport throws, and a `FailureClassifier` decides what the throw means.
sealed class PushResult {
  const PushResult();
}

/// The write was applied (or was a replay of one that was).
final class PushApplied extends PushResult {
  const PushApplied({required this.version, this.entity});

  /// The entity's version after the write.
  final int version;

  /// The server's canonical entity after the write, if it returns one.
  final JsonMap? entity;
}

/// The entity changed on the server since [PushRequest.baseVersion].
final class PushConflict extends PushResult {
  const PushConflict({required this.serverVersion, this.serverEntity});

  final int serverVersion;

  /// The server's current entity; null if it was deleted there.
  final JsonMap? serverEntity;
}

/// The server will never accept this write as it is (validation, forbidden).
final class PushRejected extends PushResult {
  const PushRejected(this.code);

  /// A stable, payload-free code such as `VALIDATION_FAILED`.
  final String code;
}

/// The server is not ready for this write yet (a deploy in progress, a
/// migration pending). Retried later without counting against the retry
/// limit.
final class PushRetryLater extends PushResult {
  const PushRetryLater(this.code, {this.retryAfter});

  final String code;
  final Duration? retryAfter;
}

/// A page request for [collection].
@immutable
class PullRequest {
  const PullRequest({required this.collection, this.cursor, this.limit = 100});

  final String collection;

  /// The token from the previous page; null for a full sync.
  final String? cursor;
  final int limit;
}

/// An entity as the server has it.
@immutable
class RemoteEntity {
  const RemoteEntity({
    required this.id,
    required this.version,
    required this.data,
  });

  final String id;
  final int version;
  final JsonMap data;
}

/// A page of changes since a cursor.
@immutable
class PullPage {
  const PullPage({
    this.upserts = const [],
    this.deletedIds = const [],
    this.nextCursor,
    this.hasMore = false,
  });

  final List<RemoteEntity> upserts;

  /// Tombstones: entities removed on the server.
  final List<String> deletedIds;

  /// Where to continue; stored once the page is applied.
  final String? nextCursor;
  final bool hasMore;
}

/// The transport port. Implement it over your HTTP client; the engine knows
/// nothing about URLs, headers or serialization.
abstract interface class SyncRemote {
  Future<PushResult> push(PushRequest request);

  Future<PullPage> pull(PullRequest request);
}
