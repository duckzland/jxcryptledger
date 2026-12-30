import 'package:jxledger/app/layout.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/core/locator.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/widgets/fields/crypto_search.dart';

import '../faker/controllers.dart';
import '../faker/runtime.dart';
import '../support/ux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final locator = CoreLocator.get;
  late TestRuntime runtime;
  late CryptosControllerFaker cryptos;

  setUp(() async {
    runtime = await bootTestRuntime();
    cryptos = CryptosControllerFaker();
    locator.registerSingleton<CryptosController>(cryptos);

    AppLayout.setActions = (_) {};
    AppLayout.setTitle = (_) {};
  });

  tearDown(() async {
    AppLayout.setActions = null;
    AppLayout.setTitle = null;
    cryptos.dispose();
    await runtime.dispose();
    locator.reset();
  });

  Future<void> pumpPage(WidgetTester tester, {required GlobalKey<FormState> formKey, required ValueChanged<int> onSelected}) => pumpApp(
    tester,
    child: Center(
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            WidgetsFieldsCryptoSearch(labelText: 'Coin', onSelected: onSelected),
            TextButton(onPressed: () => formKey.currentState!.validate(), child: const Text('Validate')),
          ],
        ),
      ),
    ),
  );

  testWidgets('searches and selects from the shared crypto fixture', (tester) async {
    final formKey = GlobalKey<FormState>();
    final selected = <int>[];
    await pumpPage(tester, formKey: formKey, onSelected: selected.add);

    await selectUxCrypto(tester, 'BTC', 1);
    expect(selected, [1]);
    expect(find.text('BTC (#1)'), findsOneWidget);
  }, timeout: widgetTestTimeout);

  testWidgets('validates a manually entered crypto ID against the controller', (tester) async {
    final formKey = GlobalKey<FormState>();
    await pumpPage(tester, formKey: formKey, onSelected: (_) {});

    await tester.enterText(uxTextField(tester, 'Coin'), 'BTC (#999)');
    await tester.tap(find.text('Validate'));
    await settleWidgets(tester);

    expect(find.text('Invalid crypto'), findsOneWidget);
  }, timeout: widgetTestTimeout);
}
