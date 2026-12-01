// ignore_for_file: avoid_print

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

const widgetTestTimeout = Timeout(Duration(minutes: 1));
const pumpAndSettleTimeout = Duration(seconds: 5);
const asyncOperationTimeout = Duration(seconds: 55);
const asyncPollingInterval = Duration(milliseconds: 250);

void reportMissingFakeMethod(String fakeName, Invocation invocation) {
  final kind = switch ((invocation.isGetter, invocation.isSetter)) {
    (true, _) => 'getter',
    (_, true) => 'setter',
    _ => 'method',
  };
  print(
    'Missing fake $kind: $fakeName.${invocation.memberName} '
    'positional=${invocation.positionalArguments} '
    'named=${invocation.namedArguments}',
  );
}

Future<void> settleWidgets(WidgetTester tester) {
  return tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    pumpAndSettleTimeout,
  );
}

Future<void> waitForAsyncCondition(
  WidgetTester tester,
  bool Function() condition, {
  required String reason,
}) async {
  final stopwatch = Stopwatch()..start();
  while (!condition()) {
    if (stopwatch.elapsed >= asyncOperationTimeout) {
      throw TimeoutException(reason, asyncOperationTimeout);
    }
    await tester.pump(asyncPollingInterval);
  }
}
