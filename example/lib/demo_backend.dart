import 'package:offline_sync/offline_sync.dart';
import 'package:offline_sync/testing.dart';

/// A fake server for the demo: the package's in-memory server plus latency and
/// a switch that doubles as the "network".
///
/// A real app implements [SyncRemote] over its HTTP client instead.
class DemoBackend implements SyncRemote {
  DemoBackend({this.latency = const Duration(milliseconds: 250)}) {
    server.seed('notes', 'welcome', {
      'title': 'Try turning the network off',
      'done': false,
    });
    server.seed('notes', 'second', {
      'title': 'Edit me offline, then reconnect',
      'done': false,
    });
  }

  final InMemoryServer server = InMemoryServer();
  final Duration latency;

  /// The demo's "airplane mode". Flip both the server and the connectivity
  /// source so the app behaves like a real device losing its connection.
  final ManualConnectivitySource connectivity = ManualConnectivitySource();

  bool get online => server.online;

  set online(bool value) {
    server.online = value;
    connectivity.online = value;
  }

  @override
  Future<PushResult> push(PushRequest request) async {
    await Future<void>.delayed(latency);
    return server.push(request);
  }

  @override
  Future<PullPage> pull(PullRequest request) async {
    await Future<void>.delayed(latency);
    return server.pull(request);
  }

  /// Another device edits the note (to show a conflict being resolved).
  void editElsewhere(String id, Map<String, Object?> patch) =>
      server.serverEdit('notes', id, patch);

  /// Another device adds a note.
  void addElsewhere(String id, String title) =>
      server.seed('notes', id, {'title': title, 'done': false});
}
