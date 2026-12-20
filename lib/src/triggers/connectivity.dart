import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Whether the device has a network at all.
///
/// This is a hint, not proof: a captive portal or a dead uplink still reports
/// "online". The engine does not trust it for correctness. It uses it only to
/// decide when to try, and learns the truth from the transport.
abstract interface class ConnectivitySource {
  Future<bool> get isOnline;

  /// Emits on every change of the online state.
  Stream<bool> get onChanged;
}

/// [ConnectivitySource] over `connectivity_plus`.
class ConnectivityPlusSource implements ConnectivitySource {
  ConnectivityPlusSource({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  @override
  Future<bool> get isOnline async {
    try {
      return _online(await _connectivity.checkConnectivity());
    } on Object {
      // The plugin is missing (tests, unsupported platform): assume online and
      // let the transport say otherwise.
      return true;
    }
  }

  @override
  Stream<bool> get onChanged =>
      _connectivity.onConnectivityChanged.map(_online).distinct();
}

/// A switch you flip yourself: tests, demos, and an in-app "work offline"
/// setting.
class ManualConnectivitySource implements ConnectivitySource {
  ManualConnectivitySource({bool online = true}) : _online = online;

  bool _online;
  final StreamController<bool> _controller = StreamController<bool>.broadcast();

  set online(bool value) {
    if (value == _online) return;
    _online = value;
    _controller.add(value);
  }

  @override
  Future<bool> get isOnline async => _online;

  @override
  Stream<bool> get onChanged => _controller.stream;

  Future<void> close() => _controller.close();
}
