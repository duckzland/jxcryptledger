import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/widgets/fields/crypto_search.dart';

import '../../faker/controllers.dart';
import '../../faker/runtime.dart';
import '../../support/ux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final locator = GetIt.instance;
  late TestRuntime runtime;
  late CryptosControllerFaker cryptos;

  setUp(() async {
    runtime = await bootTestRuntime();
    cryptos = CryptosControllerFaker();
    locator.registerSingleton<CryptosController>(cryptos);
  });

  tearDown(() async {
    cryptos.dispose();
    await runtime.dispose();
    await locator.reset();
  });

  Future<void> pumpSearchForm(
    WidgetTester tester, {
    required GlobalKey<FormState> formKey,
    required ValueChanged<int> onSelected,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WidgetsFieldsCryptoSearch(
                    labelText: 'Coin',
                    onSelected: onSelected,
                  ),
                  TextButton(
                    onPressed: () => formKey.currentState!.validate(),
                    child: const Text('Validate'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);
  }

  testWidgets('searches and selects from the shared crypto fixture', (
    tester,
  ) async {
    final formKey = GlobalKey<FormState>();
    final selected = <int>[];
    await pumpSearchForm(tester, formKey: formKey, onSelected: selected.add);

    await selectUxCrypto(tester, 'BTC', 1);
    expect(selected, [1]);
    expect(find.text('BTC (#1)'), findsOneWidget);
  });

  testWidgets('validates a manually entered crypto ID against the controller', (
    tester,
  ) async {
    final formKey = GlobalKey<FormState>();
    await pumpSearchForm(tester, formKey: formKey, onSelected: (_) {});

    await tester.enterText(uxTextField(tester, 'Coin'), 'BTC (#999)');
    await tester.tap(find.text('Validate'));
    await settleWidgets(tester);

    expect(find.text('Invalid crypto'), findsOneWidget);
  });
}
