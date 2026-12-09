import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/widgets/screens/fetch_cryptos.dart';

import '../../faker/controllers.dart';
import '../../support/ux.dart';

void main() {
  final locator = GetIt.instance;
  late CryptosControllerFaker cryptos;

  setUp(() async {
    await locator.reset();
    cryptos = CryptosControllerFaker(fetchResult: testCryptos);
    locator.registerSingleton<CryptosController>(cryptos);
  });

  tearDown(() async => locator.reset());

  testWidgets('fetch cryptos screen downloads and updates state', (
    tester,
  ) async {
    cryptos.setCryptos([]);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WidgetsScreensFetchCryptos(description: 'Fetch description'),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Cryptocurrency data not available'), findsOneWidget);
    expect(find.text('Fetch description'), findsOneWidget);

    await tester.tap(find.text('Download'));
    await settleWidgets(tester);
    expect(cryptos.fetchCount, 1);
  });
}
