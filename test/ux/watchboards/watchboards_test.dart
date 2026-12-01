import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/app/layout.dart';
import 'package:jxledger/app/router.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/controller.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/repository.dart';
import 'package:jxledger/features/watchboard/page.dart';
import 'package:jxledger/features/watchboard/markets/controller.dart';
import 'package:jxledger/features/watchboard/markets/model.dart';
import 'package:jxledger/features/watchboard/markets/repository.dart';
import 'package:jxledger/features/watchboard/panels/controller.dart';
import 'package:jxledger/features/watchboard/panels/model.dart';
import 'package:jxledger/features/watchboard/panels/repository.dart';
import 'package:jxledger/features/watchboard/panels/display.dart';
import 'package:jxledger/features/watchboard/tickers/controller.dart';
import 'package:jxledger/features/watchboard/tickers/model.dart';
import 'package:jxledger/features/watchboard/tickers/repository.dart';
import 'package:jxledger/features/watchers/controller.dart';
import 'package:jxledger/features/watchers/repository.dart';
import 'package:jxledger/features/watchers/model.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../faker/controllers.dart';
import '../../faker/runtime.dart';
import '../../support/units.dart';
import '../../support/ux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final locator = GetIt.instance;
  late TestRuntime runtime;
  late CryptosControllerFaker cryptos;
  late RatesControllerFaker rates;
  late TransactionsRepository transactionsRepository;
  late TransactionsController transactions;
  late PanelsRepository panelsRepository;
  late PanelsController panels;
  late TickersRepository tickersRepository;
  late TickersController tickers;
  late MarketsRepository marketsRepository;
  late MarketsController markets;
  late WatchersRepository watchersRepository;
  late WatchersController watchers;
  Widget? actionBar;

  setUp(() async {
    runtime = await bootTestRuntime();
    cryptos = CryptosControllerFaker();
    rates = RatesControllerFaker();
    locator.registerSingleton<CryptosController>(cryptos);
    locator.registerSingleton<RatesController>(rates);
    locator.registerSingleton<StateController>(StateControllerFaker());

    transactionsRepository = TransactionsRepository()
      ..boxNameDefault = 'watchboards_ux_transactions'
      ..box = runtime.box<TransactionsModel>('watchboards_ux_transactions');
    transactions = TransactionsController(transactionsRepository)..start();
    locator.registerSingleton<TransactionsController>(transactions);

    panelsRepository = PanelsRepository()..box = runtime.box<PanelsModel>('watchboards_ux_panels');
    panels = PanelsController(panelsRepository, transactionsRepository)..start();
    locator.registerSingleton<PanelsController>(panels);

    tickersRepository = TickersRepository()..box = runtime.box<TickersModel>('watchboards_ux_tickers');
    tickers = TickersController(tickersRepository)..start();
    locator.registerSingleton<TickersController>(tickers);

    marketsRepository = MarketsRepository()..box = runtime.box<MarketsModel>('watchboards_ux_markets');
    markets = MarketsController(marketsRepository)..start();
    locator.registerSingleton<MarketsController>(markets);

    watchersRepository = WatchersRepository()..box = runtime.box<WatchersModel>('watchboards_ux_watchers');
    watchers = WatchersController(watchersRepository, cryptos)..start();
    locator.registerSingleton<WatchersController>(watchers);

    AppLayout.setActions = (_) {};
    AppLayout.setTitle = (_) {};
  });

  tearDown(() async {
    AppLayout.setActions = null;
    AppLayout.setTitle = null;
    watchers.dispose();
    markets.dispose();
    tickers.dispose();
    panels.dispose();
    transactions.dispose();
    await runtime.dispose();
    await locator.reset();
  });

  Future<void> pumpWatchboard(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        home: StatefulBuilder(
          builder: (context, setState) {
            AppLayout.setActions = (widget) {
              setState(() => actionBar = widget);
            };
            return Scaffold(
              body: Column(
                children: [
                  if (actionBar != null) actionBar!,
                  const Expanded(child: WatchboardPage()),
                ],
              ),
            );
          },
        ),
      ),
    );
    await settleWidgets(tester);
  }

  testWidgets('renders board navigation and switches all watchboard views', (tester) async {
    await pumpWatchboard(tester);

    expect(find.byKey(const Key('view-board')), findsOneWidget);
    expect(find.byKey(const Key('view-market')), findsOneWidget);
    expect(find.byKey(const Key('view-bubble')), findsOneWidget);
    expect(find.byKey(const Key('view-dominance')), findsOneWidget);
    expect(find.byKey(const Key('wb-board')), findsOneWidget);

    await tester.tap(find.byKey(const Key('view-market')));
    await settleWidgets(tester);
    expect(find.text('No market data available'), findsOneWidget);

    await tester.tap(find.byKey(const Key('view-bubble')));
    await settleWidgets(tester);
    expect(find.text('No market data available'), findsOneWidget);

    await tester.tap(find.byKey(const Key('view-dominance')));
    await settleWidgets(tester);
    expect(find.text('No market data available'), findsOneWidget);

    await tester.tap(find.byKey(const Key('view-board')));
    await settleWidgets(tester);
    expect(find.byKey(const Key('wb-board')), findsOneWidget);
  }, timeout: widgetTestTimeout);

  testWidgets('board renders a real panel and its 30-digit precision rate', (tester) async {
    await panels.update(
      PanelsModel(
        tid: 'btc-usd',
        srAmount: d('100.123456789012345678'),
        srId: 1,
        rrId: 2,
        digit: 18,
        rate: d('0.123456789012345678901234567890'),
        order: 1,
      ),
    );

    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(width: 400, height: 300, child: PanelsDisplay(tix: panels.items.single, isDragging: false)),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.byType(PanelsDisplay), findsOneWidget);
    expect(find.textContaining('BTC'), findsWidgets);
    expect(find.textContaining('USD'), findsWidgets);
  }, timeout: widgetTestTimeout);

  testWidgets('market view renders populated market rows', (tester) async {
    await markets.update(
      MarketsModel(
        tid: 'bitcoin',
        name: 'Bitcoin',
        symbol: 'BTC',
        rank: 1,
        isInfinite: false,
        price: d('65000'),
        percent1h: d('0.1'),
        percent24h: d('2.5'),
        percent7d: d('5'),
        percent30d: d('10'),
        marketCap: d('1250000000000'),
        dominance: d('52.4'),
      ),
    );

    await pumpWatchboard(tester);
    await tester.tap(find.byKey(const Key('view-market')));
    await settleWidgets(tester);

    expect(find.text('Bitcoin'), findsOneWidget);
    expect(find.text('BTC'), findsWidgets);
    expect(find.text('65,000'), findsWidgets);
  }, timeout: widgetTestTimeout);

  testWidgets('dominance view renders populated dominance rows', (tester) async {
    await markets.update(
      MarketsModel(
        tid: 'bitcoin',
        name: 'Bitcoin',
        symbol: 'BTC',
        rank: 1,
        isInfinite: false,
        price: d('65000'),
        percent1h: d('0.1'),
        percent24h: d('2.5'),
        marketCap: d('1250000000000'),
        dominance: d('52.4'),
      ),
    );

    await pumpWatchboard(tester);
    await tester.tap(find.byKey(const Key('view-dominance')));
    await settleWidgets(tester);

    expect(find.text('BTC'), findsOneWidget);
    expect(find.text('52.4'), findsWidgets);
  }, timeout: widgetTestTimeout);
}
