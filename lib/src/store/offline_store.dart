import 'dart:async';

import 'package:uuid/uuid.dart';

import '../engine/sync_engine.dart';
import '../json.dart';
import '../model/cached_entity.dart';
import '../model/mutation.dart';
import '../model/queue_summary.dart';

/// The app-facing API: local-first reads, optimistic writes.
///
/// A write is one transaction that updates the cache (so the UI changes at
/// once) and appends to the outbox (so it is delivered later). Nothing here
/// waits for the network.
class OfflineStore {
  OfflineStore(
    this._engine, {
    this.refreshAfter = const Duration(minutes: 5),
    Uuid uuid = const Uuid(),
  }) : _uuid = uuid;

  final SyncEngine _engine;
  final Uuid _uuid;

  /// How old a collection may get before reading it also fetches it again.
  final Duration refreshAfter;

  final StreamController<void> _changes = StreamController<void>.broadcast(
    sync: true,
  );

  /// Fires after every local write. Feed it to the coordinator so a change is
  /// delivered soon without the app calling sync itself.
  Stream<void> get localChanges => _changes.stream;

  /// Writes waiting for delivery.
  Stream<QueueSummary> watchQueue() => _engine.outbox.watchSummary();

  /// The queued writes, in delivery order, including those that need
  /// attention (see [Mutation.state]).
  Future<List<Mutation>> queued() => _engine.outbox.all();

  Collection collection(String name) => Collection._(this, name);

  Future<void> _write(Future<void> Function() body) async {
    await _engine.database.transaction(body);
    if (!_changes.isClosed) _changes.add(null);
  }

  Future<void> close() => _changes.close();
}

/// One collection of entities.
class Collection {
  Collection._(this._store, this.name);

  final OfflineStore _store;
  final String name;

  SyncEngine get _engine => _store._engine;

  /// A fresh id. Entities are created offline, so ids come from the client.
  String newId() => _store._uuid.v4();

  EntityRef _ref(String id) => EntityRef(name, id);

  /// The cached entities, newest change first.
  ///
  /// Emits the cache straight away and keeps emitting as it changes. If the
  /// collection is stale (or was never fetched) a refresh runs in the
  /// background; its result arrives through the same stream. A failed refresh
  /// leaves the cache as it was.
  Stream<List<CachedEntity>> watchAll() async* {
    unawaited(_refreshIfStale());
    yield* _engine.entities.watchCollection(name);
  }

  Stream<CachedEntity?> watch(String id) async* {
    unawaited(_refreshIfStale());
    yield* _engine.entities.watch(_ref(id));
  }

  Future<List<CachedEntity>> getAll() => _engine.entities.list(name);

  Future<CachedEntity?> get(String id) => _engine.entities.get(_ref(id));

  Future<void> create(String id, JsonMap data) => _store._write(() async {
    await _engine.entities.createLocal(_ref(id), data);
    await _engine.outbox.enqueue(
      entity: _ref(id),
      operation: MutationOperation.create,
      payload: data,
    );
  });

  /// Applies [patch] (only the changed fields) to an existing entity.
  Future<void> update(String id, JsonMap patch) => _store._write(() async {
    await _engine.entities.patchLocal(_ref(id), patch);
    await _engine.outbox.enqueue(
      entity: _ref(id),
      operation: MutationOperation.update,
      payload: patch,
    );
  });

  Future<void> delete(String id) => _store._write(() async {
    if (!await _engine.entities.deleteLocal(_ref(id))) return;
    final queued = await _engine.outbox.enqueue(
      entity: _ref(id),
      operation: MutationOperation.delete,
    );
    // The server never heard of it: the queued create was cancelled, so
    // nothing will acknowledge the delete and the row can go right now.
    if (queued == null) await _engine.entities.remove(_ref(id));
  });

  Future<void> _refreshIfStale() async {
    if (!await _engine.cursors.isStale(name, _store.refreshAfter)) return;
    try {
      await _engine.sync(collections: {name}, push: false);
    } on Object {
      // Best effort: the cache stays valid, and the engine's observer already
      // saw the failure.
    }
  }
}
