import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';
import 'package:offline_sync/src/database/sync_database.dart';

import '../generated_migrations/sync/generated/schema.dart';
import '../generated_migrations/sync/generated/schema_v1.dart' as v1;
import '../generated_migrations/sync/generated/schema_v2.dart' as v2;
import '../generated_migrations/sync/generated/schema_v3.dart' as v3;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('v1 to v3 produces exactly the v3 schema', () async {
    final schema = await verifier.schemaAt(1);
    final db = SyncDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 3);
    await db.close();
  });

  test('v2 to v3 produces exactly the v3 schema', () async {
    final schema = await verifier.schemaAt(2);
    final db = SyncDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 3);
    await db.close();
  });

  test(
    'v2 to v3 keeps queued writes and starts their deferrals at zero',
    () async {
      final createdAt = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
      await verifier.testWithDataIntegrity(
        oldVersion: 2,
        newVersion: 3,
        createOld: v2.DatabaseAtV2.new,
        createNew: v3.DatabaseAtV3.new,
        openTestedDatabase: SyncDatabase.new,
        createItems: (batch, oldDb) {
          batch.insert(
            oldDb.outbox,
            v2.OutboxData(
              id: 1,
              collection: 'notes',
              entityId: 'a',
              operation: 'update',
              payload: '{"title":"t"}',
              attempts: 2,
              state: 'pending',
              createdAt: createdAt,
              idempotencyKey: 'k1',
              failureCode: 'HTTP_503',
            ),
          );
        },
        validateItems: (db) async {
          final row = await db.select(db.outbox).getSingle();
          expect(row.idempotencyKey, 'k1');
          expect(row.attempts, 2);
          expect(row.failureCode, 'HTTP_503');
          expect(row.deferrals, 0);
        },
      );
    },
  );

  test('v1 to v3 keeps queued writes and gives them unique keys', () async {
    final createdAt = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
    v1.OutboxData oldRow(int id, String entity, String state, int attempts) =>
        v1.OutboxData(
          id: id,
          collection: 'notes',
          entityId: entity,
          operation: 'update',
          payload: '{"title":"t$id"}',
          attempts: attempts,
          state: state,
          createdAt: createdAt,
        );

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 3,
      createOld: v1.DatabaseAtV1.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: SyncDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.outbox, [
          oldRow(1, 'a', 'pending', 0),
          oldRow(2, 'a', 'pending', 3),
          oldRow(3, 'b', 'needsAttention', 8),
        ]);
        batch.insert(
          oldDb.entityCache,
          v1.EntityCacheData(
            collection: 'notes',
            entityId: 'a',
            data: '{"title":"x"}',
            base: '{"title":"x"}',
            version: 4,
            dirty: 1,
            deleted: 0,
            updatedAt: createdAt,
          ),
        );
      },
      validateItems: (db) async {
        final rows = await db.select(db.outbox).get();
        expect(rows.map((r) => r.id), [1, 2, 3]);
        expect(rows.map((r) => r.idempotencyKey), [
          'legacy-1',
          'legacy-2',
          'legacy-3',
        ]);
        expect(rows.map((r) => r.attempts), [0, 3, 8]);
        expect(rows.last.state, 'needsAttention');
        expect(rows.every((r) => r.nextAttemptAt == null), isTrue);
        final cache = await db.select(db.entityCache).getSingle();
        expect(cache.version, 4);
        expect(cache.dirty, 1);
      },
    );
  });

  test('the idempotency key is unique after the upgrade', () async {
    final schema = await verifier.schemaAt(1);
    final db = SyncDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 3);
    Future<void> insert(String key) => db
        .into(db.outbox)
        .insert(
          OutboxCompanion.insert(
            collection: 'notes',
            entityId: 'a',
            operation: MutationOperation.update,
            payload: '{}',
            state: MutationState.pending,
            createdAt: DateTime.utc(2026),
            idempotencyKey: Value(key),
          ),
        );
    await insert('k');
    await expectLater(insert('k'), throwsA(isA<Exception>()));
    await db.close();
  });
}
