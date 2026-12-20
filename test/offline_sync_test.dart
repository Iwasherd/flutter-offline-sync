import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';
import 'package:offline_sync/testing.dart';

Future<void> eventually(FutureOr<bool> Function() check) async {
  for (var i = 0; i < 200; i++) {
    if (await check()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('condition not met in time');
}

void main() {
  testWidgets('offline edits are delivered when the network returns', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = SyncDatabase(NativeDatabase.memory());
      final server = InMemoryServer()..online = false;
      final connectivity = ManualConnectivitySource(online: false);
      final sync = OfflineSync(
        engine: SyncEngine(
          database: db,
          remote: server,
          collections: const ['notes'],
        ),
        connectivity: connectivity,
        lifecycle: AppLifecycleStream().changes,
      );
      await sync.start();
      final notes = sync.store.collection('notes');

      await notes.create('a', {'title': 'written on a plane'});
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(server.received, isEmpty, reason: 'offline: nothing is sent');
      expect((await notes.get('a'))!.dirty, isTrue);

      server.online = true;
      connectivity.online = true;
      await eventually(() => server.peek('notes', 'a') != null);
      await eventually(() async => !(await notes.get('a'))!.dirty);
      expect(server.peek('notes', 'a'), {'title': 'written on a plane'});

      await sync.dispose();
      await connectivity.close();
      await db.close();
    });
  });

  test('the lifecycle stream attaches only while listened to', () async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    final states = <AppLifecycleState>[];
    final sub = AppLifecycleStream().changes.listen(states.add);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpEventQueue();
    await sub.cancel();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await pumpEventQueue();
    expect(states, [AppLifecycleState.paused, AppLifecycleState.resumed]);
  });
}
