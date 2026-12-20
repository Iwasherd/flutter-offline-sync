import 'package:drift/drift.dart';

import '../clock.dart';
import '../database/sync_database.dart';

/// A time-limited lease on "draining the queue", stored in the database.
///
/// The app and a background task (a silent-push handler, a periodic job) run
/// in separate isolates and open the same SQLite file, so an in-memory flag
/// cannot keep them from delivering the same write twice. The lease can: it
/// is taken and renewed in a transaction, and it expires by itself if its
/// holder is killed mid-run.
class LeaseStore {
  LeaseStore(this._db, {Clock clock = systemClock}) : _clock = clock;

  static const _rowId = 1;

  final SyncDatabase _db;
  final Clock _clock;

  /// Takes the lease if it is free, expired or already [holder]'s.
  Future<bool> acquire(String holder, Duration ttl) {
    return _db.transaction(() async {
      final now = _clock();
      final row = await (_db.select(
        _db.drainLease,
      )..where((t) => t.id.equals(_rowId))).getSingleOrNull();
      if (row != null && row.holder != holder && row.expiresAt.isAfter(now)) {
        return false;
      }
      await _db
          .into(_db.drainLease)
          .insertOnConflictUpdate(
            DrainLeaseCompanion.insert(
              id: Value(_rowId),
              holder: holder,
              expiresAt: now.add(ttl),
            ),
          );
      return true;
    });
  }

  /// When the current lease runs out, or null if nobody holds one. A caller
  /// that could not [acquire] it uses this to know when to try again.
  Future<DateTime?> expiresAt() async {
    final row = await (_db.select(
      _db.drainLease,
    )..where((t) => t.id.equals(_rowId))).getSingleOrNull();
    return row?.expiresAt;
  }

  /// Extends the lease. False means it was lost (it expired and someone else
  /// took it): the caller must stop delivering.
  Future<bool> renew(String holder, Duration ttl) async {
    final now = _clock();
    final updated =
        await (_db.update(_db.drainLease)
              ..where((t) => t.id.equals(_rowId) & t.holder.equals(holder)))
            .write(DrainLeaseCompanion(expiresAt: Value(now.add(ttl))));
    return updated > 0;
  }

  Future<void> release(String holder) async {
    await (_db.delete(
      _db.drainLease,
    )..where((t) => t.id.equals(_rowId) & t.holder.equals(holder))).go();
  }
}
