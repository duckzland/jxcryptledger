import 'dart:io';

import 'mode.dart';

const bool isProd = bool.fromEnvironment('dart.vm.product');

void logln(String message, [String group = "CORE"]) {
  if (isProd) return;

  final prefix = CoreMode.isServer ? "SRV" : "CLT";
  final ts = DateTime.now().toIso8601String().substring(11, 26);

  if (CoreMode.isServer) {
    try {
      final file = File('server_log.txt');
      file.writeAsStringSync('[JX][$ts][$prefix][$group] $message\n', mode: FileMode.append, flush: true);
    } catch (e) {
      stdout.writeln('[JX][$ts][$prefix][$group] Failed to write log: $e');
    }
  } else {
    stdout.writeln('[JX][$ts][$prefix][$group] $message');
  }
}
