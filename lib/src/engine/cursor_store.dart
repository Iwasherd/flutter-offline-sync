import 'package:drift/drift.dart';

import '../clock.dart';
import '../database/sync_database.dart';

/// Pull position and freshness per collection.
class CursorStore {
  CursorStore(this._db, {Clock clock = systemClock}) : _clock = clock;

  final SyncDatabase _db;
  final Clock _clock;

  Future<String?> cursorOf(String collection) async {
    final row = await _row(collection);
    return row?.cursor;
  }

  /// When the collection last finished a pull page, or null if never.
  Future<DateTime?> lastSyncedAt(String collection) async =>
      (await _row(collection))?.lastSyncedAt;

  Future<bool> isStale(String collection, Duration maxAge) async {
    final at = await lastSyncedAt(collection);
    return at == null || _clock().difference(at) > maxAge;
  }

  Future<void> save(String collection, String? cursor) async {
    await _db
        .into(_db.syncCursors)
        .insertOnConflictUpdate(
          SyncCursorsCompanion.insert(
            collection: collection,
            cursor: Value(cursor),
            lastSyncedAt: _clock(),
          ),
        );
  }

  /// Forgets the position so the next pull is a full one.
  Future<void> reset(String collection) async {
    await (_db.delete(
      _db.syncCursors,
    )..where((t) => t.collection.equals(collection))).go();
  }

  Future<SyncCursor?> _row(String collection) => (_db.select(
    _db.syncCursors,
  )..where((t) => t.collection.equals(collection))).getSingleOrNull();
}
