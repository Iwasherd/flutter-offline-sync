import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../json.dart';
import '../model/mutation.dart';

/// Everything a resolver may look at when a write found a newer server copy.
@immutable
class ConflictContext {
  const ConflictContext({
    required this.mutation,
    required this.serverVersion,
    this.base,
    this.local,
    this.server,
  });

  /// The write that was rejected.
  final Mutation mutation;

  /// The last state the server confirmed to this client: the common ancestor.
  final JsonMap? base;

  /// What the user currently sees (base plus all queued writes).
  final JsonMap? local;

  /// The server's current entity; null if it was deleted there.
  final JsonMap? server;
  final int serverVersion;
}

/// What to do about a conflict.
sealed class ConflictResolution {
  const ConflictResolution();
}

/// Drop the local write and take the server's copy.
final class AcceptServer extends ConflictResolution {
  const AcceptServer();
}

/// Deliver the write again, against the server's current version, with this
/// content. The content becomes a new request (a new idempotency key).
final class RetryWith extends ConflictResolution {
  const RetryWith(this.payload, {this.operation});

  final JsonMap payload;

  /// Change the kind of write, for example turning an update of an entity the
  /// server deleted into a create. Null keeps the current one.
  final MutationOperation? operation;
}

/// Park the write for a human. Both sides are kept: the payload in the queue
/// and the server's copy in [Mutation.conflictSnapshot].
final class Escalate extends ConflictResolution {
  const Escalate();
}

/// Decides conflicts. Pure: no I/O, so policies are unit-testable.
abstract interface class ConflictResolver {
  ConflictResolution resolve(ConflictContext context);
}

/// The server's copy always wins; local changes that conflict are dropped.
class ServerWinsResolver implements ConflictResolver {
  const ServerWinsResolver();

  @override
  ConflictResolution resolve(ConflictContext context) => const AcceptServer();
}

/// The local write always wins: it is replayed over whatever the server has.
/// An update of an entity deleted on the server re-creates it.
class ClientWinsResolver implements ConflictResolver {
  const ClientWinsResolver();

  @override
  ConflictResolution resolve(ConflictContext context) {
    final m = context.mutation;
    switch (m.operation) {
      case MutationOperation.create:
        // The server already has this id. Replaying a create cannot work.
        return const AcceptServer();
      case MutationOperation.update:
        if (context.server == null) {
          return RetryWith(
            context.local ?? m.payload,
            operation: MutationOperation.create,
          );
        }
        return RetryWith(m.payload);
      case MutationOperation.delete:
        return context.server == null
            ? const AcceptServer()
            : const RetryWith({});
    }
  }
}

/// What to do with a field both sides changed, to different values.
enum FieldConflictPolicy { preferLocal, preferServer, escalate }

/// What to do with an update of an entity the server deleted.
enum DeletedOnServerPolicy { acceptDeletion, recreate, escalate }

/// Field-level three-way merge of an update patch.
///
/// A field is a *real* conflict only if the server changed it since [base]
/// and to a different value than the local write. Every other field of the
/// patch is safe to replay, so two people editing different fields of the
/// same entity never lose each other's work.
class ThreeWayMergeResolver implements ConflictResolver {
  const ThreeWayMergeResolver({
    this.onFieldConflict = FieldConflictPolicy.preferLocal,
    this.onDeletedOnServer = DeletedOnServerPolicy.escalate,
  });

  final FieldConflictPolicy onFieldConflict;
  final DeletedOnServerPolicy onDeletedOnServer;

  static const _equality = DeepCollectionEquality();

  @override
  ConflictResolution resolve(ConflictContext context) {
    final m = context.mutation;
    switch (m.operation) {
      case MutationOperation.create:
        return const AcceptServer();
      case MutationOperation.delete:
        // Deleting is explicit intent, and idempotent if already deleted.
        return context.server == null
            ? const AcceptServer()
            : const RetryWith({});
      case MutationOperation.update:
        break;
    }
    final server = context.server;
    if (server == null) {
      return switch (onDeletedOnServer) {
        DeletedOnServerPolicy.acceptDeletion => const AcceptServer(),
        DeletedOnServerPolicy.recreate => RetryWith(
          context.local ?? m.payload,
          operation: MutationOperation.create,
        ),
        DeletedOnServerPolicy.escalate => const Escalate(),
      };
    }
    final base = context.base ?? const <String, Object?>{};
    final patch = <String, Object?>{};
    for (final entry in m.payload.entries) {
      final key = entry.key;
      final serverChanged = !_equality.equals(server[key], base[key]);
      final sameValue = _equality.equals(server[key], entry.value);
      if (sameValue) continue; // Already what the server has.
      if (!serverChanged) {
        patch[key] = entry.value;
        continue;
      }
      switch (onFieldConflict) {
        case FieldConflictPolicy.preferLocal:
          patch[key] = entry.value;
        case FieldConflictPolicy.preferServer:
          break;
        case FieldConflictPolicy.escalate:
          return const Escalate();
      }
    }
    return patch.isEmpty ? const AcceptServer() : RetryWith(patch);
  }
}
