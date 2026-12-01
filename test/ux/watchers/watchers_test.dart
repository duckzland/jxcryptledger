import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/app/layout.dart';
import 'package:jxledger/app/router.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/watchers/buttons.dart';
import 'package:jxledger/features/watchers/controller.dart';
import 'package:jxledger/features/watchers/model.dart';
import 'package:jxledger/features/watchers/page.dart';
import 'package:jxledger/features/watchers/repository.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../faker/controllers.dart';
import '../../faker/runtime.dart';
import '../../support/units.dart';
import '../../support/ux.dart';

WatchersModel _watcher({
  String wid = 'watcher-ux',
  int sent = 0,
  int operator = 2,
  String message = 'Test watcher notification',
  Map<String, dynamic> meta = const {},
}) {
  return WatchersModel(
    wid: wid,
    srId: 1,
    rrId: 2,
    rates: d('2.5'),
    sent: sent,
    operator: operator,
    limit: 3,
    duration: 5,
    message: message,
    timestamp: DateTime.now()
        .toUtc()
        .subtract(const Duration(hours: 1))
        .microsecondsSinceEpoch,
    meta: meta,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final locator = GetIt.instance;
  late TestRuntime runtime;
  late CryptosControllerFaker cryptos;
  late RatesControllerFaker rates;
  late WatchersRepository repository;
  late WatchersController controller;

  setUp(() async {
    runtime = await bootTestRuntime();
    cryptos = CryptosControllerFaker();
    rates = RatesControllerFaker();
    locator.registerSingleton<CryptosController>(cryptos);
    locator.registerSingleton<RatesController>(rates);
    locator.registerSingleton<StateController>(StateControllerFaker());
    repository = WatchersRepository()
      ..box = runtime.box<WatchersModel>('watchers_ux_test');
    controller = WatchersController(repository, cryptos)..start();
    locator.registerSingleton<WatchersController>(controller);

    AppLayout.setActions = (_) {};
    AppLayout.setTitle = (_) {};
  });

  tearDown(() async {
    AppLayout.setActions = null;
    AppLayout.setTitle = null;
    controller.dispose();
    cryptos.dispose();
    rates.dispose();
    await runtime.dispose();
    await locator.reset();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        home: const Scaffold(body: WatchersPage()),
      ),
    );
    await settleWidgets(tester);
  }

  testWidgets('prompts for cryptocurrency data when none is available', (
    tester,
  ) async {
    cryptos.setCryptos([]);

    await pumpPage(tester);

    expect(find.text('Cryptocurrency data not available'), findsOneWidget);
    expect(
      find.text(
        'You need to fetch the latest crypto list before adding rate watcher.',
      ),
      findsOneWidget,
    );
    expect(find.text('Download'), findsOneWidget);
  });

  testWidgets('shows add and import actions for an empty watcher list', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(find.text('Add Rate Watcher'), findsOneWidget);
    expect(find.text('Add New'), findsOneWidget);
    expect(find.text('Import'), findsOneWidget);
  });

  testWidgets('creates a watcher from the empty page form', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('Add New'));
    await settleWidgets(tester);

    expect(find.text('New Rate Watcher'), findsOneWidget);
    await selectUxCrypto(tester, 'BTC', 1, index: 0);
    await selectUxCrypto(tester, 'USD', 2, index: 1);
    await tester.enterText(uxTextField(tester, 'Rate'), '2.5');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Create'));
    await settleWidgets(tester);

    expect(controller.items, hasLength(1));
    expect(controller.items.single.srId, 1);
    expect(controller.items.single.rrId, 2);
    expect(controller.items.single.rates, d('2.5'));
    expect(controller.items.single.operator, 2);
    expect(controller.items.single.limit, 3);
    expect(controller.items.single.duration, 60);
    expect(controller.items.single.sent, 0);
    expect(find.text('New Rate Watcher'), findsNothing);
    expect(find.text('BTC'), findsOneWidget);
  });

  testWidgets(
    'form validation prevents saving a watcher without required data',
    (tester) async {
      await pumpPage(tester);

      await tester.tap(find.text('Add New'));
      await settleWidgets(tester);
      await tester.tap(find.text('Create'));
      await settleWidgets(tester);

      expect(find.text('Crypto is required'), findsNWidgets(2));
      expect(controller.items, isEmpty);
    },
  );

  testWidgets('renders watcher rows and their available actions', (
    tester,
  ) async {
    await controller.add(_watcher());

    await pumpPage(tester);

    expect(find.text('BTC'), findsOneWidget);
    expect(find.text('USD'), findsOneWidget);
    expect(find.text('>'), findsOneWidget);
    expect(find.text('2.5'), findsOneWidget);
    expect(find.byTooltip('Edit this rate watcher'), findsOneWidget);
    expect(find.byTooltip('Delete this rate watcher'), findsOneWidget);
    expect(find.byTooltip('Test sending notification'), findsOneWidget);
  });

  testWidgets('row notification button sends the selected watcher message', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        home: Scaffold(
          body: WatchersButtons(
            tx: _watcher(),
            wxController: controller,
            onAction: () {},
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    await tester.tap(find.byTooltip('Test sending notification'));
    await settleWidgets(tester);

    expect(runtime.ipcClient.lastKey, 'notification');
    expect(runtime.ipcClient.lastPayload, 'Test watcher notification');
  });
}
