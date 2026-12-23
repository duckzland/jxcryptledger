import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/core/locator.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/widgets/fields/crypto_search.dart';

import '../../faker/controllers.dart';
import '../../support/ux.dart';

void main() {
  final locator = CoreLocator.getit;
  late CryptosControllerFaker cryptos;

  setUp(() async {
    locator.reset();
    cryptos = CryptosControllerFaker();
    locator.registerSingleton<CryptosController>(cryptos);
  });

  tearDown(() => locator.reset());

  testWidgets('crypto search selects a crypto and validates text', (tester) async {
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WidgetsFieldsCryptoSearch(initialValue: 1, onSelected: (id) => selected = id)),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('BTC (#1)'), findsOneWidget);
    await tester.tap(find.byType(TextFormField));
    await tester.enterText(find.byType(TextFormField), 'USD');
    await tester.pump(const Duration(milliseconds: 100));
    await settleWidgets(tester);

    await tester.tap(find.text('USD (#2)').last);
    await settleWidgets(tester);
    expect(selected, 2);
  });

  testWidgets('crypto search reset reports -1', (tester) async {
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WidgetsFieldsCryptoSearch(initialValue: 1, onSelected: (id) => selected = id)),
      ),
    );
    await settleWidgets(tester);

    await tester.tap(find.byTooltip('Reset selection'));
    await settleWidgets(tester);
    expect(selected, -1);
  });
}
