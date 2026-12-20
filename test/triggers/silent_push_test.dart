import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';

import '../support/harness.dart';

class _Recording implements Syncable {
  _Recording(this.report);

  final SyncReport report;
  Set<String>? collections;
  Duration? budget;
  bool? push;

  @override
  Future<SyncReport> sync({
    Set<String>? collections,
    bool push = true,
    Duration? budget,
  }) async {
    this.collections = collections;
    this.budget = budget;
    this.push = push;
    return report;
  }
}

void main() {
  group('SilentPushMessage', () {
    test('reads the collections the server names', () {
      expect(const SilentPushMessage({'sync': 'notes, tags'}).collections, {
        'notes',
        'tags',
      });
    });

    test('no hint means anything may have changed', () {
      expect(const SilentPushMessage({}).collections, isNull);
      expect(const SilentPushMessage({'sync': ' '}).collections, isNull);
      expect(const SilentPushMessage({'sync': 3}).collections, isNull);
    });
  });

  group('SyncSilentPushHandler', () {
    test('runs a bounded sync of the named collections', () async {
      final engine = _Recording(
        const SyncReport(outcome: SyncOutcome.completed),
      );
      await SyncSilentPushHandler(
        engine,
        budget: const Duration(seconds: 12),
      ).handle(const SilentPushMessage({'sync': 'notes'}));
      expect(engine.collections, {'notes'});
      expect(engine.budget, const Duration(seconds: 12));
    });

    test('reports new data, no data and failure', () async {
      Future<BackgroundSyncResult> result(SyncReport r) =>
          SyncSilentPushHandler(
            _Recording(r),
          ).handle(const SilentPushMessage({}));

      expect(
        await result(
          const SyncReport(outcome: SyncOutcome.completed, pulled: 2),
        ),
        BackgroundSyncResult.newData,
      );
      expect(
        await result(
          const SyncReport(outcome: SyncOutcome.completed, pushed: 1),
        ),
        BackgroundSyncResult.newData,
      );
      expect(
        await result(const SyncReport(outcome: SyncOutcome.completed)),
        BackgroundSyncResult.noData,
      );
      expect(
        await result(const SyncReport(outcome: SyncOutcome.skipped)),
        BackgroundSyncResult.noData,
      );
      expect(
        await result(const SyncReport(outcome: SyncOutcome.offline)),
        BackgroundSyncResult.failed,
      );
      expect(
        await result(const SyncReport(outcome: SyncOutcome.authRequired)),
        BackgroundSyncResult.failed,
      );
    });

    test('an engine crash is a failed result, not an exception', () async {
      final handler = SyncSilentPushHandler(_Throwing());
      expect(
        await handler.handle(const SilentPushMessage({})),
        BackgroundSyncResult.failed,
      );
    });
  });

  test(
    'a background run builds its own session and always closes it',
    () async {
      final h = Harness();
      addTearDown(h.close);
      h.server.seed('notes', 'a', {'t': 1});
      var closed = false;

      final result = await runBackgroundSync(
        () async => BackgroundSyncSession(
          engine: h.engine,
          close: () async => closed = true,
        ),
        message: const SilentPushMessage({'sync': 'notes'}),
      );

      expect(result, BackgroundSyncResult.newData);
      expect(await h.notes.getAll(), hasLength(1));
      expect(closed, isTrue);
    },
  );

  test('the session is closed even when the run throws', () async {
    final h = Harness();
    addTearDown(h.close);
    var closed = false;
    final engine = SyncEngine(
      database: h.db,
      remote: h.server,
      collections: const ['notes'],
      canSync: () async => throw StateError('boom'),
    );
    final result = await runBackgroundSync(
      () async => BackgroundSyncSession(
        engine: engine,
        close: () async => closed = true,
      ),
    );
    expect(result, BackgroundSyncResult.failed);
    expect(closed, isTrue);
  });
}

class _Throwing implements Syncable {
  @override
  Future<SyncReport> sync({
    Set<String>? collections,
    bool push = true,
    Duration? budget,
  }) => throw StateError('boom');
}
