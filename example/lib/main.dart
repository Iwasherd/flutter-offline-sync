import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/material.dart';
import 'package:offline_sync/offline_sync.dart';

import 'demo_backend.dart';
import 'notes_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // One SQLite file holds the queue and the cache. WAL lets a background
  // isolate open the same file.
  final database = SyncDatabase(
    driftDatabase(
      name: 'offline_sync_demo',
      native: DriftNativeOptions(
        setup: (db) => db.execute('PRAGMA journal_mode = WAL'),
      ),
    ),
  );
  final backend = DemoBackend();
  final sync = OfflineSync(
    engine: SyncEngine(
      database: database,
      remote: backend,
      collections: const ['notes'],
    ),
    connectivity: backend.connectivity,
    lifecycle: AppLifecycleStream().changes,
  );

  runApp(NotesApp(sync: sync, backend: backend));
}

class NotesApp extends StatefulWidget {
  const NotesApp({super.key, required this.sync, required this.backend});

  final OfflineSync sync;
  final DemoBackend backend;

  @override
  State<NotesApp> createState() => _NotesAppState();
}

class _NotesAppState extends State<NotesApp> {
  @override
  void initState() {
    super.initState();
    widget.sync.start();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Offline notes',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: NotesPage(sync: widget.sync, backend: widget.backend),
    );
  }
}
