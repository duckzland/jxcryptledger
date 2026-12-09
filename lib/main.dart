import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'core/runtime/locators/server.dart' deferred as server;
import 'core/runtime/locators/client.dart' deferred as client;

Future<void> main(List<String> args) async {
  if (Platform.isWindows == false && Platform.isLinux == false) {
    throw ("App only support windows or linux");
  }

  if (const bool.fromEnvironment('dart.library.js_util')) {
    throw ("App doesn't support web mode");
  }

  // Needed for socket binding chain
  WidgetsFlutterBinding.ensureInitialized();

  if (args.contains("--server")) {
    await server.loadLibrary();
    await server.init();
  } else {
    await client.loadLibrary();
    await client.init();
  }
}
