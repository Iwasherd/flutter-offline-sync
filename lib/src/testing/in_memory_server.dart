import 'dart:collection';

import '../json.dart';
import '../model/mutation.dart';
import '../policy/failure.dart';
import '../remote/remote.dart';

/// A small versioned server that lives in memory, for tests and demos.
///
/// It behaves like a well-built backend, so the engine's guarantees can be
/// shown against something real:
///
/// * optimistic concurrency: a write with a stale base version is a conflict;
/// * idempotency: a repeated key replays the first answer and applies once;
/// * a change feed with tombstones, paged by an opaque cursor;
/// * scripted faults: lost responses, timeouts, 5xx, 401, rejections.
class InMemoryServer implements SyncRemote {
  /// Reachable. When false every call fails as "no connection".
  bool online = true;

  /// Return a code to reject a write permanently (validation).
  String? Function(PushRequest request)? validate;

  /// Every write the server received, applied or not, in arrival order.
  final List<PushRequest> received = [];

  /// How many pull requests the server answered.
  int pullCount = 0;

  /// Number of writes that actually changed state (replays excluded).
  int applyCount = 0;

  final Map<String, _Row> _rows = {};
  final Map<String, PushResult> _replies = {};
  final Queue<_Fault> _faults = Queue();
  int _seq = 0;

  static String _key(String collection, String id) => '$collection/$id';

  /// Fails the next [times] pushes with [error]. With [applyFirst] the write
  /// is applied before failing: the *response* is lost, the case idempotency
  /// keys exist for.
  void failNextPush(Object error, {int times = 1, bool applyFirst = false}) {
    for (var i = 0; i < times; i++) {
      _faults.add(_Fault(error, applyFirst));
    }
  }

  /// Fails the next pull with [error].
  Object? failNextPull;

  /// The current entity, or null if missing or deleted.
  JsonMap? peek(String collection, String id) {
    final row = _rows[_key(collection, id)];
    return row == null || row.deleted ? null : {...row.data};
  }

  int? versionOf(String collection, String id) =>
      _rows[_key(collection, id)]?.version;

  /// Puts an entity on the server, as another device would.
  int seed(String collection, String id, JsonMap data) {
    final row = _rows.putIfAbsent(
      _key(collection, id),
      () => _Row(collection, id),
    );
    row.data = {...data};
    row.deleted = false;
    row.version += 1;
    row.seq = ++_seq;
    return row.version;
  }

  /// Patches an entity on the server, as another device would.
  int serverEdit(String collection, String id, JsonMap patch) {
    final row = _rows[_key(collection, id)]!;
    return seed(collection, id, {...row.data, ...patch});
  }

  /// Deletes an entity on the server, as another device would.
  void serverDelete(String collection, String id) {
    final row = _rows[_key(collection, id)]!;
    row.deleted = true;
    row.version += 1;
    row.seq = ++_seq;
  }

  @override
  Future<PushResult> push(PushRequest request) async {
    if (!online) throw const SyncRemoteException.offline();
    received.add(request);
    if (_faults.isNotEmpty) {
      final fault = _faults.removeFirst();
      if (fault.applyFirst) _apply(request);
      throw fault.error;
    }
    return _apply(request);
  }

  PushResult _apply(PushRequest r) {
    final replay = _replies[r.idempotencyKey];
    if (replay != null) return replay;
    final rejection = validate?.call(r);
    if (rejection != null) return PushRejected(rejection);

    final key = _key(r.collection, r.entityId);
    final row = _rows[key];
    final exists = row != null && !row.deleted;
    PushResult result;
    switch (r.operation) {
      case MutationOperation.create:
        if (exists) {
          result = PushConflict(
            serverVersion: row.version,
            serverEntity: {...row.data},
          );
        } else {
          final v = seed(r.collection, r.entityId, r.payload);
          result = PushApplied(
            version: v,
            entity: peek(r.collection, r.entityId),
          );
          applyCount++;
        }
      case MutationOperation.update:
        if (!exists) {
          result = PushConflict(serverVersion: row?.version ?? 0);
        } else if (r.baseVersion != null && r.baseVersion != row.version) {
          result = PushConflict(
            serverVersion: row.version,
            serverEntity: {...row.data},
          );
        } else {
          final v = seed(r.collection, r.entityId, {...row.data, ...r.payload});
          result = PushApplied(
            version: v,
            entity: peek(r.collection, r.entityId),
          );
          applyCount++;
        }
      case MutationOperation.delete:
        if (!exists) {
          result = PushApplied(version: row?.version ?? 0);
        } else if (r.baseVersion != null && r.baseVersion != row.version) {
          result = PushConflict(
            serverVersion: row.version,
            serverEntity: {...row.data},
          );
        } else {
          serverDelete(r.collection, r.entityId);
          result = PushApplied(version: row.version);
          applyCount++;
        }
    }
    // Only outcomes that are final are replayed; a conflict is re-evaluated.
    if (result is PushApplied || result is PushRejected) {
      _replies[r.idempotencyKey] = result;
    }
    return result;
  }

  @override
  Future<PullPage> pull(PullRequest request) async {
    if (!online) throw const SyncRemoteException.offline();
    pullCount++;
    final fault = failNextPull;
    if (fault != null) {
      failNextPull = null;
      throw fault;
    }
    final after = int.tryParse(request.cursor ?? '') ?? 0;
    final changed =
        _rows.values
            .where((r) => r.collection == request.collection && r.seq > after)
            .toList()
          ..sort((a, b) => a.seq.compareTo(b.seq));
    final page = changed.take(request.limit).toList();
    return PullPage(
      upserts: [
        for (final r in page)
          if (!r.deleted)
            RemoteEntity(id: r.id, version: r.version, data: {...r.data}),
      ],
      deletedIds: [
        for (final r in page)
          if (r.deleted) r.id,
      ],
      nextCursor: page.isEmpty ? request.cursor : '${page.last.seq}',
      hasMore: changed.length > page.length,
    );
  }
}

class _Row {
  _Row(this.collection, this.id);

  final String collection;
  final String id;
  JsonMap data = {};
  bool deleted = false;
  int version = 0;
  int seq = 0;
}

class _Fault {
  _Fault(this.error, this.applyFirst);

  final Object error;
  final bool applyFirst;
}
