import 'dart:math';

import 'package:drift/native.dart';
import 'package:offline_sync/offline_sync.dart';
import 'package:offline_sync/testing.dart';

/// A clock the test moves by hand.
class FakeClock {
  FakeClock([DateTime? start]) : _now = start ?? DateTime.utc(2026, 1, 1, 12);

  DateTime _now;

  DateTime call() => _now;

  void advance(Duration d) => _now = _now.add(d);
}

/// An engine over an in-memory database, an in-memory server and a fake
/// clock, with deterministic backoff (no jitter).
class Harness {
  Harness({
    ConflictResolver? resolver,
    RetryPolicy? retry,
    this.collections = const ['notes'],
    Future<bool> Function()? canSync,
    SyncObserver? observer,
    SyncDatabase? database,
    String? leaseHolder,
    InMemoryServer? server,
    FakeClock? clock,
    int pageSize = 100,
    SyncRemote? remote,
    Duration requestTimeout = const Duration(seconds: 30),
  }) : clock = clock ?? FakeClock(),
       server = server ?? InMemoryServer(),
       db = database ?? SyncDatabase(NativeDatabase.memory()) {
    engine = SyncEngine(
      database: db,
      remote: remote ?? this.server,
      pageSize: pageSize,
      collections: collections,
      conflictResolver: resolver ?? const ThreeWayMergeResolver(),
      retryPolicy:
          retry ??
          RetryPolicy(backoff: Backoff(jitterRatio: 0, random: Random(1))),
      clock: this.clock.call,
      canSync: canSync,
      observer: observer,
      leaseHolder: leaseHolder,
      requestTimeout: requestTimeout,
    );
    store = OfflineStore(engine);
    notes = store.collection('notes');
  }

  final List<String> collections;
  final FakeClock clock;
  final InMemoryServer server;
  final SyncDatabase db;
  late final SyncEngine engine;
  late final OfflineStore store;
  late final Collection notes;

  Future<void> close() async {
    await store.close();
    engine.dispose();
    await db.close();
  }
}
