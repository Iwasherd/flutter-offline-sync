import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'engine/sync_engine.dart';
import 'store/offline_store.dart';
import 'triggers/connectivity.dart';
import 'triggers/sync_coordinator.dart';

/// Wires the pieces for the common case: an [engine], the [store] the UI
/// talks to, and a [coordinator] that syncs on connectivity, lifecycle,
/// local writes and backoff expiry.
///
/// Everything it composes is public and usable alone; this class only
/// connects them.
class OfflineSync {
  OfflineSync({
    required this.engine,
    ConnectivitySource? connectivity,
    Stream<AppLifecycleState>? lifecycle,
    Duration refreshAfter = const Duration(minutes: 5),
  }) {
    store = OfflineStore(engine, refreshAfter: refreshAfter);
    coordinator = SyncCoordinator(
      engine: engine,
      connectivity: connectivity,
      lifecycle: lifecycle,
      localChanges: store.localChanges,
    );
  }

  final SyncEngine engine;
  late final OfflineStore store;
  late final SyncCoordinator coordinator;

  Future<void> start() => coordinator.start();

  Future<void> dispose() async {
    await coordinator.dispose();
    await store.close();
    engine.dispose();
  }
}
