import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/core/log.dart';
import 'package:jxledger/core/mode.dart';

void main() {
  test('server logln appends a prefixed entry to server_log.txt', () async {
    final file = File('server_log.txt');
    if (await file.exists()) await file.delete();

    CoreMode.isServer = true;
    logln('Core log test', 'TEST');

    expect(await file.exists(), isTrue);
    final content = await file.readAsString();
    expect(content, contains('[JX]['));
    expect(content, contains('[SRV][TEST] Core log test'));

    await file.delete();
    CoreMode.isServer = false;
  });
}
