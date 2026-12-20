import 'package:drift/drift.dart';

import '../model/mutation.dart';
import 'sync_database.steps.dart';
import 'tables.dart';

part 'sync_database.g.dart';

/// The local database: the mutation queue, the entity cache, pull cursors and
/// the drain lease.
///
/// Apps open it over their own executor (`NativeDatabase`, `drift_flutter`),
/// so the file location, encryption and journal mode stay their decision. For
/// a background isolate that opens the same file, use WAL mode.
@DriftDatabase(tables: [Outbox, EntityCache, SyncCursors, DrainLease])
class SyncDatabase extends _$SyncDatabase {
  SyncDatabase(super.e);

  /// Version history (see `drift_schemas/` for the frozen snapshots):
  ///
  /// 1. Outbox, entity cache, cursors.
  /// 2. Outbox gains idempotency keys, a base version, retry backoff and the
  ///    conflict snapshot; the drain lease table is added.
  /// 3. Outbox gains the "retry later" counter (`deferrals`).
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: stepByStep(
      from1To2: _from1To2,
      from2To3: (m, schema) async {
        await m.addColumn(schema.outbox, schema.outbox.deferrals);
      },
    ),
  );

  /// Writes queued by version 1 have no idempotency key. They get a
  /// deterministic one (`legacy-<id>`) before the unique index is built, so
  /// the index never sees duplicates and a redelivery of an old write is
  /// still de-duplicated by the server.
  static Future<void> _from1To2(Migrator m, Schema2 schema) async {
    await m.addColumn(schema.outbox, schema.outbox.idempotencyKey);
    await m.addColumn(schema.outbox, schema.outbox.baseVersion);
    await m.addColumn(schema.outbox, schema.outbox.nextAttemptAt);
    await m.addColumn(schema.outbox, schema.outbox.failureCode);
    await m.addColumn(schema.outbox, schema.outbox.conflictSnapshot);
    await m.database.customStatement(
      "UPDATE outbox SET idempotency_key = 'legacy-' || id "
      "WHERE idempotency_key = ''",
    );
    await m.create(schema.outboxIdempotencyKey);
    await m.create(schema.outboxEntity);
    await m.create(schema.drainLease);
  }
}
