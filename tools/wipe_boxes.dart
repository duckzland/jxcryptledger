import 'dart:io';

import 'package:hive_ce/hive_ce.dart';
import 'package:jxledger/core/env.dart';
import 'package:jxledger/core/log.dart' show logln;

Future<void> main() async {
  final rootEnvPath = Platform.script.resolve('../.env').toFilePath();
  CoreEnv.load(path: rootEnvPath);

  logln("Wiping Hive boxes...", "TOOLS");

  final dir = CoreEnv.get("APP_DATA_DIR");
  Hive.init(dir);

  final boxes = [
    'settings_box',
    'transactions_box',
    'cryptos_box',
    'rates_box',
    'watchers_box',
    'panels_box',
    'tickers_box',
    'markets_box',
    'archives_box',
  ];

  for (final boxName in boxes) {
    try {
      await Hive.deleteBoxFromDisk(boxName);
      logln("Deleted box: $boxName", "TOOLS");
    } catch (e) {
      logln("Failed to delete $boxName: $e", "TOOLS");
    }
  }

  logln("Done.", "TOOLS");
  exit(0);
}
