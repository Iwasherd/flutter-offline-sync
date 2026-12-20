import 'dart:async';

import '../engine/sync_engine.dart';
import '../engine/sync_report.dart';

/// A data-only ("silent") push, reduced to what sync needs.
class SilentPushMessage {
  const SilentPushMessage(this.data);

  /// The data key that names what changed: `{"sync": "notes,tags"}`.
  static const collectionsKey = 'sync';

  /// The push's data map, exactly as the messaging plugin delivered it.
  final Map<String, Object?> data;

  /// Collections the server says changed; null means "anything may have".
  Set<String>? get collections {
    final raw = data[collectionsKey];
    if (raw is! String || raw.trim().isEmpty) return null;
    return raw
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet();
  }
}

/// What a background run found, shaped for the platform's expectations (iOS
/// asks for new data, no data or failed).
enum BackgroundSyncResult { newData, noData, failed }

/// The hook between "the OS woke the app" and the engine.
///
/// The package deliberately has no messaging dependency. The app registers
/// its own handler (a messaging plugin's background handler, a WorkManager
/// task, an APNs callback) and forwards to this interface.
abstract interface class SilentPushHandler {
  Future<BackgroundSyncResult> handle(SilentPushMessage message);
}

/// Runs a short, bounded sync for a silent push.
///
/// Silent pushes are best effort: the OS may delay or drop them and allows
/// only a few seconds to run, so this pulls just the collections the push
/// names, with a time [budget], and the app also syncs on resume.
class SyncSilentPushHandler implements SilentPushHandler {
  SyncSilentPushHandler(
    this._engine, {
    this.budget = const Duration(seconds: 20),
  });

  final Syncable _engine;
  final Duration budget;

  @override
  Future<BackgroundSyncResult> handle(SilentPushMessage message) async {
    final SyncReport report;
    try {
      report = await _engine.sync(
        collections: message.collections,
        budget: budget,
      );
    } on Object {
      return BackgroundSyncResult.failed;
    }
    return switch (report.outcome) {
      SyncOutcome.offline ||
      SyncOutcome.authRequired => BackgroundSyncResult.failed,
      _ when report.pulled > 0 || report.pushed > 0 =>
        BackgroundSyncResult.newData,
      _ => BackgroundSyncResult.noData,
    };
  }
}

/// An engine opened for one background run, and how to close it.
class BackgroundSyncSession {
  const BackgroundSyncSession({required this.engine, required this.close});

  final SyncEngine engine;
  final Future<void> Function() close;
}

/// Runs the engine in an isolate that has no app state.
///
/// A background isolate shares nothing with the UI isolate except the SQLite
/// file, so [open] builds the whole stack from scratch (database over the same
/// file in WAL mode, remote, engine). The engine's lease keeps it from
/// draining the queue while the foreground app does.
Future<BackgroundSyncResult> runBackgroundSync(
  Future<BackgroundSyncSession> Function() open, {
  SilentPushMessage message = const SilentPushMessage({}),
}) async {
  final session = await open();
  try {
    return await SyncSilentPushHandler(session.engine).handle(message);
  } finally {
    await session.close();
  }
}
