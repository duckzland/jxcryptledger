// ignore_for_file: avoid_print

import 'dart:async';

import 'package:jxledger/app/layout.dart';
import 'package:jxledger/app/root.dart';
import 'package:jxledger/app/shaders.dart';
import 'package:material_ui/material_ui.dart';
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

Finder uxTextField(WidgetTester tester, String label, {int index = 0}) {
  final decorators = find.byWidgetPredicate((widget) => widget is InputDecorator && widget.decoration.labelText == label);
  return find.ancestor(of: decorators.at(index), matching: find.byType(TextField)).first;
}

Future<void> pumpApp(
  WidgetTester tester, {
  Widget? child,
  Widget? app,
  String title = '',
  bool useLayout = false,
  Size surfaceSize = const Size(1800, 1100),
}) async {
  assert(child != null || app != null);
  await AppShaders.init();
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    app ??
        MaterialApp(
          navigatorKey: rootNavigatorKey,
          home: useLayout ? AppLayout(title: title, child: child!) : Scaffold(body: child!),
        ),
  );
  await settleWidgets(tester);
}

Future<void> selectUxCrypto(WidgetTester tester, String symbol, int id, {int index = 0}) async {
  final field = uxTextField(tester, 'Coin', index: index);
  await tester.tap(field);
  await tester.enterText(field, symbol);
  await tester.pump(const Duration(milliseconds: 100));
  await settleWidgets(tester);
  await tester.tap(find.text('$symbol (#$id)').last);
  await settleWidgets(tester);
}

Future<void> settleWidgets(WidgetTester tester) {
  return tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, pumpAndSettleTimeout);
}

Future<void> waitForAsyncCondition(WidgetTester tester, bool Function() condition, {required String reason}) async {
  final stopwatch = Stopwatch()..start();
  while (!condition()) {
    if (stopwatch.elapsed >= asyncOperationTimeout) {
      throw TimeoutException(reason, asyncOperationTimeout);
    }
    await tester.pump(asyncPollingInterval);
  }
}
