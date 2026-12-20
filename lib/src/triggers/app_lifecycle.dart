import 'dart:async';

import 'package:flutter/widgets.dart';

/// The app's lifecycle as a stream: `resumed` when it comes to the foreground.
///
/// The observer is attached while the stream has a listener and detached when
/// the last one cancels, so nothing leaks.
class AppLifecycleStream {
  AppLifecycleStream({WidgetsBinding? binding}) : _binding = binding;

  final WidgetsBinding? _binding;

  Stream<AppLifecycleState> get changes {
    late final _Observer observer;
    final controller = StreamController<AppLifecycleState>.broadcast(
      onListen: () =>
          (_binding ?? WidgetsBinding.instance).addObserver(observer),
      onCancel: () =>
          (_binding ?? WidgetsBinding.instance).removeObserver(observer),
    );
    observer = _Observer(controller.add);
    return controller.stream;
  }
}

class _Observer with WidgetsBindingObserver {
  _Observer(this._onState);

  final void Function(AppLifecycleState) _onState;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _onState(state);
}
