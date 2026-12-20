import 'dart:async';

import 'package:drift/drift.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Several in-memory databases per test file is intentional.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  await testMain();
}
