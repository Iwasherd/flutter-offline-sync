import 'package:drift/drift.dart';

import '../clock.dart';
import '../database/sync_database.dart';
import '../json.dart';
import '../model/cached_entity.dart';
import '../model/mutation.dart';
import '../remote/remote.dart';

/// What a pull page did to the cache.
class PullApplied {
  const PullApplied({this.applied = 0, this.skippedDirty = 0});

  final int applied;

  /// Rows left alone because a local change is queued for them.
  final int skippedDirty;
}

/// The entity cache: the only thing the UI reads.
///
/// The invariant that keeps it honest: for a row with queued writes,
/// `data == fold(base, queued writes)`. [rebuild] re-establishes it from the
/// last server-confirmed state after anything changes the queue (an
/// acknowledgement, a conflict, a discard).
class EntityStore {
  EntityStore(this._db, {Clock clock = systemClock}) : _clock = clock;

  final SyncDatabase _db;
  final Clock _clock;

  Future<CachedEntity?> get(
    EntityRef ref, {
    bool includeDeleted = false,
  }) async {
    final row = await _row(ref);
    if (row == null || (row.deleted && !includeDeleted)) return null;
    return _toEntity(row);
  }

  Future<List<CachedEntity>> list(String collection) async {
    return (await _visible(collection).get()).map(_toEntity).toList();
  }

  Stream<List<CachedEntity>> watchCollection(String collection) =>
      _visible(collection).watch().map((rows) => rows.map(_toEntity).toList());

  Stream<CachedEntity?> watch(EntityRef ref) {
    final query = _db.select(_db.entityCache)
      ..where(
        (t) =>
            t.collection.equals(ref.collection) &
            t.entityId.equals(ref.id) &
            t.deleted.equals(false),
      );
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : _toEntity(row),
    );
  }

  // Local writes. Call these in the same transaction as the outbox enqueue.

  /// Shows a new entity immediately.
  Future<void> createLocal(EntityRef ref, JsonMap data) async {
    final existing = await _row(ref);
    if (existing != null && !existing.deleted) {
      throw StateError('$ref already exists');
    }
    await _db
        .into(_db.entityCache)
        .insertOnConflictUpdate(
          EntityCacheCompanion.insert(
            collection: ref.collection,
            entityId: ref.id,
            data: encodeJson(data),
            updatedAt: _clock(),
            // A re-create after a queued delete starts a new server life.
            base: const Value(null),
            version: const Value(null),
            dirty: const Value(true),
            deleted: const Value(false),
          ),
        );
  }

  /// Applies a patch on top of what the user currently sees.
  Future<void> patchLocal(EntityRef ref, JsonMap patch) async {
    final row = await _row(ref);
    if (row == null || row.deleted) throw StateError('$ref does not exist');
    await (_db.update(_db.entityCache)..where(_is(ref))).write(
      EntityCacheCompanion(
        data: Value(encodeJson({...decodeJson(row.data), ...patch})),
        dirty: const Value(true),
        updatedAt: Value(_clock()),
      ),
    );
  }

  /// Hides an entity until the server confirms its deletion. Returns false if
  /// there was nothing to delete.
  Future<bool> deleteLocal(EntityRef ref) async {
    final row = await _row(ref);
    if (row == null || row.deleted) return false;
    await (_db.update(_db.entityCache)..where(_is(ref))).write(
      EntityCacheCompanion(
        deleted: const Value(true),
        dirty: const Value(true),
        updatedAt: Value(_clock()),
      ),
    );
    return true;
  }

  Future<void> remove(EntityRef ref) async {
    await (_db.delete(_db.entityCache)..where(_is(ref))).go();
  }

  // Sync side.

  /// Merges a pull page. Rows with queued local writes are never overwritten:
  /// that is what lets the user keep editing offline, and the difference
  /// surfaces as a conflict when the write is pushed.
  Future<PullApplied> applyRemotePage(
    String collection, {
    required List<RemoteEntity> upserts,
    required List<String> deletedIds,
  }) {
    return _db.transaction(() async {
      var applied = 0;
      var skipped = 0;
      for (final remote in upserts) {
        final ref = EntityRef(collection, remote.id);
        final existing = await _row(ref);
        if (existing != null && existing.dirty) {
          skipped++;
          continue;
        }
        final known = existing?.version;
        if (known != null && remote.version < known) continue; // Stale page.
        final json = encodeJson(remote.data);
        await _db
            .into(_db.entityCache)
            .insertOnConflictUpdate(
              EntityCacheCompanion.insert(
                collection: collection,
                entityId: remote.id,
                data: json,
                updatedAt: _clock(),
                base: Value(json),
                version: Value(remote.version),
                dirty: const Value(false),
                deleted: const Value(false),
              ),
            );
        applied++;
      }
      for (final id in deletedIds) {
        final ref = EntityRef(collection, id);
        final existing = await _row(ref);
        if (existing == null) continue;
        if (existing.dirty) {
          skipped++;
          continue;
        }
        await remove(ref);
        applied++;
      }
      return PullApplied(applied: applied, skippedDirty: skipped);
    });
  }

  /// Settles an acknowledged write. [remaining] are the writes still queued
  /// for the entity, after [mutation] was removed.
  Future<void> acknowledge(
    Mutation mutation, {
    required int? version,
    required JsonMap? serverEntity,
    required List<Mutation> remaining,
  }) async {
    final ref = mutation.entity;
    final row = await _row(ref);
    if (row == null) return; // Deleted locally while the write was in flight.
    switch (mutation.operation) {
      case MutationOperation.delete:
        if (remaining.isEmpty) {
          await remove(ref);
        } else {
          await rebuild(ref, base: null, version: null, queued: remaining);
        }
      case MutationOperation.create:
      case MutationOperation.update:
        final base =
            serverEntity ??
            (mutation.operation == MutationOperation.create
                ? mutation.payload
                : {...?decodeJsonOrNull(row.base), ...mutation.payload});
        await rebuild(ref, base: base, version: version, queued: remaining);
    }
  }

  /// Recomputes the row from the last confirmed state plus the queued writes.
  Future<void> rebuild(
    EntityRef ref, {
    required JsonMap? base,
    required int? version,
    required List<Mutation> queued,
  }) async {
    if (base == null && queued.isEmpty) {
      await remove(ref);
      return;
    }
    var data = <String, Object?>{...?base};
    var deleted = false;
    for (final m in queued) {
      switch (m.operation) {
        case MutationOperation.create:
          data = {...m.payload};
          deleted = false;
        case MutationOperation.update:
          data = {...data, ...m.payload};
        case MutationOperation.delete:
          deleted = true;
      }
    }
    await _db
        .into(_db.entityCache)
        .insertOnConflictUpdate(
          EntityCacheCompanion.insert(
            collection: ref.collection,
            entityId: ref.id,
            data: encodeJson(data),
            updatedAt: _clock(),
            base: Value(base == null ? null : encodeJson(base)),
            version: Value(version),
            dirty: Value(queued.isNotEmpty),
            deleted: Value(deleted),
          ),
        );
  }

  Future<EntityRow?> _row(EntityRef ref) =>
      (_db.select(_db.entityCache)..where(_is(ref))).getSingleOrNull();

  Expression<bool> Function($EntityCacheTable) _is(EntityRef ref) =>
      (t) => t.collection.equals(ref.collection) & t.entityId.equals(ref.id);

  SimpleSelectStatement<$EntityCacheTable, EntityRow> _visible(
    String collection,
  ) => _db.select(_db.entityCache)
    ..where((t) => t.collection.equals(collection) & t.deleted.equals(false))
    ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);

  CachedEntity _toEntity(EntityRow row) => CachedEntity(
    ref: EntityRef(row.collection, row.entityId),
    data: decodeJson(row.data),
    base: decodeJsonOrNull(row.base),
    version: row.version,
    dirty: row.dirty,
    updatedAt: row.updatedAt,
  );
}
