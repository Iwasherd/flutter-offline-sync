import 'package:drift/drift.dart';

import '../model/mutation.dart';

/// Stores a [DateTime] as UTC epoch milliseconds.
///
/// Drift's default stores seconds, which would round the sub-second backoff
/// deadlines this package schedules.
class EpochMillisConverter extends TypeConverter<DateTime, int> {
  const EpochMillisConverter();

  @override
  DateTime fromSql(int fromDb) =>
      DateTime.fromMillisecondsSinceEpoch(fromDb, isUtc: true);

  @override
  int toSql(DateTime value) => value.millisecondsSinceEpoch;
}

/// The mutation queue: writes made locally and not yet acknowledged.
@DataClassName('OutboxRow')
@TableIndex(
  name: 'outbox_idempotency_key',
  unique: true,
  columns: {#idempotencyKey},
)
@TableIndex(name: 'outbox_entity', columns: {#collection, #entityId})
class Outbox extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get collection => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => textEnum<MutationOperation>()();

  /// JSON object: the entity for a create, a patch for an update.
  TextColumn get payload => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get state => textEnum<MutationState>()();
  IntColumn get createdAt => integer().map(const EpochMillisConverter())();

  // Added in schema 2.

  /// Sent with every delivery attempt; unique, so a write is never queued twice.
  TextColumn get idempotencyKey => text().withDefault(const Constant(''))();

  /// The server version this write was made against. Null for a create.
  IntColumn get baseVersion => integer().nullable()();

  /// Earliest time of the next delivery attempt (retry backoff).
  IntColumn get nextAttemptAt =>
      integer().map(const EpochMillisConverter()).nullable()();

  /// Stable, payload-free reason a write needs attention.
  TextColumn get failureCode => text().nullable()();

  /// JSON of the server's copy at the time of an unresolved conflict.
  TextColumn get conflictSnapshot => text().nullable()();

  // Added in schema 3.

  /// How often the server answered "retry later". Counted apart from
  /// [attempts] (those answers do not charge the retry budget), so a server
  /// that never stops saying it can still not keep a write polling forever.
  IntColumn get deferrals => integer().withDefault(const Constant(0))();
}

/// The local copy of server entities, read first by the UI.
@DataClassName('EntityRow')
class EntityCache extends Table {
  TextColumn get collection => text()();
  TextColumn get entityId => text()();

  /// JSON object: what the user sees (server state plus local edits).
  TextColumn get data => text()();

  /// JSON object: the last state the server confirmed. The common ancestor
  /// of a three-way merge. Null for an entity the server has not seen.
  TextColumn get base => text().nullable()();

  /// The server version of [base]. Null for an entity the server has not seen.
  IntColumn get version => integer().nullable()();

  /// A queued write exists for this entity. A pull does not overwrite it.
  BoolColumn get dirty => boolean().withDefault(const Constant(false))();

  /// A queued delete exists: hidden from reads until the server confirms.
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer().map(const EpochMillisConverter())();

  @override
  Set<Column> get primaryKey => {collection, entityId};
}

/// Pull position per collection.
class SyncCursors extends Table {
  TextColumn get collection => text()();

  /// Opaque server token; null before the first pull completes.
  TextColumn get cursor => text().nullable()();
  IntColumn get lastSyncedAt => integer().map(const EpochMillisConverter())();

  @override
  Set<Column> get primaryKey => {collection};
}

/// A single-row lease that keeps two isolates (the app and a background
/// task) from draining the queue at the same time.
class DrainLease extends Table {
  IntColumn get id => integer()();
  TextColumn get holder => text()();
  IntColumn get expiresAt => integer().map(const EpochMillisConverter())();

  @override
  Set<Column> get primaryKey => {id};
}
