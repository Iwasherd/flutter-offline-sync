import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';
import 'package:offline_sync_example/demo_backend.dart';
import 'package:offline_sync_example/main.dart';

/// Lets drift's streams and the sync engine make progress (they use real
/// timers and isolates-free async I/O, which the test's fake clock holds back).
Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pump();
}

/// Settles until [done] holds, or fails after a couple of seconds.
Future<void> settleUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 60 && !done(); i++) {
    await settle(tester);
  }
  expect(done(), isTrue, reason: 'the UI did not reach the expected state');
}

void main() {
  testWidgets('notes are shown from the cache and edited offline', (
    tester,
  ) async {
    final database = SyncDatabase(NativeDatabase.memory());
    final backend = DemoBackend(latency: Duration.zero);
    final sync = OfflineSync(
      engine: SyncEngine(
        database: database,
        remote: backend,
        collections: const ['notes'],
      ),
      connectivity: backend.connectivity,
    );
    // Start inside runAsync: the engine's timers must be real ones.
    await tester.runAsync(
      () => tester.pumpWidget(NotesApp(sync: sync, backend: backend)),
    );
    await settleUntil(
      tester,
      () => find.text('Try turning the network off').evaluate().isNotEmpty,
    );

    // Go offline and tick the first note: the UI changes at once.
    await tester.tap(find.byType(Switch));
    await settle(tester);
    await tester.runAsync(() => tester.tap(find.byType(Checkbox).first));
    await settleUntil(
      tester,
      () => find.text('Waiting to sync').evaluate().isNotEmpty,
    );
    expect(backend.server.received, isEmpty);

    // Back online: the change reaches the server and the badge goes away.
    await tester.tap(find.byType(Switch));
    await settleUntil(
      tester,
      () => find.text('Waiting to sync').evaluate().isEmpty,
    );
    expect(backend.server.received, hasLength(1));
    final sent = backend.server.received.single;
    expect(sent.operation, MutationOperation.update);
    expect(sent.payload, {'done': true});
    expect(backend.server.peek('notes', sent.entityId)!['done'], isTrue);

    // Tear down: drop the widgets, let drift's stream clean-up timers fire in
    // the test's fake time, then close the engine and database for real.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() async {
      await sync.dispose();
      await backend.connectivity.close();
      await database.close();
    });
  });
}
