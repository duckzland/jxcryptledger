import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/app/router.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/cryptos/model.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/controller.dart';
import 'package:jxledger/features/transactions/dialogs/batch_trade.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/repository.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../faker/runtime.dart';
import '../../support/ux.dart';
import '../../units/transactions/support.dart';

class _TestCryptosController extends ChangeNotifier
    implements CryptosController {
  final cryptos = [
    CryptosModel(
      id: 1,
      name: 'Source Coin',
      symbol: 'SRC',
      status: 1,
      active: 1,
    ),
    CryptosModel(
      id: 2,
      name: 'Result Coin',
      symbol: 'RES',
      status: 1,
      active: 1,
    ),
    CryptosModel(
      id: 3,
      name: 'Target Coin',
      symbol: 'USD',
      status: 1,
      active: 1,
    ),
  ];

  @override
  String? getSymbol(int id) =>
      cryptos.where((crypto) => crypto.id == id).firstOrNull?.symbol;

  @override
  List<CryptosModel> filter(String query) =>
      cryptos.where((crypto) => crypto.searchKey.contains(query)).toList();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    reportMissingFakeMethod('_TestCryptosController', invocation);
    return super.noSuchMethod(invocation);
  }
}

class _TestRatesController extends ChangeNotifier implements RatesController {
  Decimal rate = Decimal.fromInt(-9999);

  @override
  void updateNeedRates() {}

  @override
  void addQueue(int sourceId, int targetId, {bool force = true}) {}

  @override
  Decimal getStoredRate(int sourceId, int targetId, {bool throwable = false}) =>
      rate;

  @override
  Future<void> deleteById(int sourceId, int targetId) async {}

  void storeRate(Decimal value) {
    rate = value;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    reportMissingFakeMethod('_TestRatesController', invocation);
    return super.noSuchMethod(invocation);
  }
}

class _TestStateController implements StateController {
  final values = <String, dynamic>{};

  @override
  dynamic get(String key, {dynamic defaultValue}) =>
      values[key] ?? defaultValue;

  @override
  void set(String key, dynamic value) => values[key] = value;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    reportMissingFakeMethod('_TestStateController', invocation);
    return super.noSuchMethod(invocation);
  }
}

void main() {
  final locator = GetIt.instance;
  late TestRuntime runtime;
  late _TestRatesController rates;
  late TransactionsRepository transactionRepository;
  late TransactionsController transactionController;
  late TransactionsTreeFixture tree;
  late List<TransactionsModel> batchRows;

  List<TransactionsModel> tradeResults() =>
      transactionRepository.extract().where((tx) => tx.rrId == 3).toList();

  setUp(() async {
    runtime = await bootTestRuntime();
    locator.registerSingleton<CryptosController>(_TestCryptosController());
    rates = _TestRatesController();
    locator.registerSingleton<RatesController>(rates);
    locator.registerSingleton<StateController>(_TestStateController());
    transactionRepository = TransactionsRepository()
      ..boxNameDefault = 'transactions_batch_trade_test'
      ..box = runtime.box<TransactionsModel>('transactions_batch_trade_test');
    transactionController = TransactionsController(transactionRepository);
    tree = TransactionsTreeFixture.complex();
    locator.registerSingleton<TransactionsController>(transactionController);
    await transactionRepository.box.replace(tree.transactions);
    transactionRepository.resetIndexes();
    transactionController.start();
    batchRows = [tree.root, tree.leaf];
  });

  tearDown(() async {
    transactionController.dispose();
    await runtime.dispose();
    await locator.reset();
  });

  Future<void> pumpTrade(
    WidgetTester tester,
    List<TransactionsModel> txs, {
    int sourceId = 2,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1100));
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        theme: ThemeData(fontFamily: 'Inter'),
        home: Scaffold(
          body: TransactionsDialogsBatchTrade(
            srId: sourceId,
            transactions: txs,
            onSave: (error) {},
          ),
        ),
      ),
    );

    await settleWidgets(tester);
  }

  Future<void> chooseTargetCoin(WidgetTester tester) async {
    final coinDecorator = find.byWidgetPredicate(
      (widget) =>
          widget is InputDecorator && widget.decoration.labelText == 'Coin',
    );
    final coinField = find
        .ancestor(of: coinDecorator, matching: find.byType(TextField))
        .first;
    await tester.ensureVisible(coinField);
    await tester.tap(coinField);
    await tester.enterText(coinField, 'USD');
    await tester.pump(const Duration(milliseconds: 100));
    await settleWidgets(tester);
    final option = find.text('USD (#3)');
    await tester.ensureVisible(option);
    await tester.tap(option);
    await settleWidgets(tester);
  }

  Future<void> enterField(
    WidgetTester tester,
    String label,
    String value, {
    int index = 0,
  }) async {
    final fields = find.byWidgetPredicate(
      (widget) =>
          widget is InputDecorator && widget.decoration.labelText == label,
    );
    final field = find
        .ancestor(of: fields.at(index), matching: find.byType(TextField))
        .first;
    await tester.enterText(field, value);
    await tester.pump(const Duration(milliseconds: 150));
  }

  Future<void> deselectSecondTransaction(WidgetTester tester) async {
    await tester.tap(find.byType(Checkbox).last);
    await settleWidgets(tester);
  }

  String amountFieldValue(WidgetTester tester, {int index = 0}) {
    final fields = find.byWidgetPredicate(
      (widget) =>
          widget is InputDecorator && widget.decoration.labelText == 'Amount',
    );
    final field = find
        .ancestor(of: fields.at(index), matching: find.byType(TextField))
        .first;
    return tester.widget<TextField>(field).controller!.text;
  }

  Future<void> confirmTrade(
    WidgetTester tester, {
    int expectedResults = 0,
    bool debug = false,
  }) async {
    await tester.tap(find.text('Trade').first);
    await settleWidgets(tester);
    await tester.tap(find.text('Trade').last);
    await tester.pump();
    if (expectedResults > 0) {
      await waitForAsyncCondition(
        tester,
        () => tradeResults().length >= expectedResults,
        reason: 'Batch trade did not persist the expected child transactions.',
      ).catchError((Object error) {
        throw error;
      });
      await tester.pump(const Duration(milliseconds: 100));
    } else {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> showCustomBalance(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Show custom balance'));
    await settleWidgets(tester);
  }

  testWidgets(
    'rate cell updates when the rates controller publishes a retrieved rate',
    (tester) async {
      await pumpTrade(tester, [tree.leaf], sourceId: 1);
      await chooseTargetCoin(tester);
      await tester.tap(find.byTooltip('Retrieve current rate'));
      await settleWidgets(tester);
      expect(find.text('2'), findsNothing);

      rates.storeRate(d('2'));
      await settleWidgets(tester);

      expect(find.text('2'), findsWidgets);
    },
    timeout: widgetTestTimeout,
  );

  Future<void> enableTakeProfit(WidgetTester tester) async {
    await tester.tap(
      find.byWidgetPredicate((widget) => widget is Checkbox).first,
    );
    await settleWidgets(tester);
  }

  testWidgets('Rate mode saves only checked transaction rows', (tester) async {
    await pumpTrade(tester, batchRows, sourceId: 1);
    await chooseTargetCoin(tester);
    await enterField(tester, 'Rate', '2');
    await deselectSecondTransaction(tester);
    await confirmTrade(tester, expectedResults: 1, debug: true);

    expect(tradeResults(), hasLength(1));
    expect(tradeResults().single.pid, tree.root.tid);
    expect(tradeResults().single.srAmount, tree.root.balance);
    expect(tradeResults().single.rrAmount, tree.root.balance * d('2'));
  }, timeout: widgetTestTimeout);

  testWidgets('Balance mode allocates totals by row balances', (tester) async {
    await pumpTrade(tester, batchRows, sourceId: 1);
    await chooseTargetCoin(tester);
    await showCustomBalance(tester);
    await enterField(tester, 'Amount', '200');
    await enterField(tester, 'Amount', '300', index: 1);
    await confirmTrade(tester, expectedResults: 2);

    final results = tradeResults();
    expect(results, hasLength(2));
    expect(results[0].pid, tree.root.tid);
    expect(results[1].pid, tree.leaf.tid);
    expect(results[0].srAmount + results[1].srAmount, d('200'));
    expect(results[0].rrAmount + results[1].rrAmount, d('300'));
  }, timeout: widgetTestTimeout);

  testWidgets('Balance mode saves only checked transaction rows', (
    tester,
  ) async {
    await pumpTrade(tester, batchRows, sourceId: 1);
    await chooseTargetCoin(tester);
    await showCustomBalance(tester);
    await deselectSecondTransaction(tester);
    await enterField(tester, 'Amount', '50');
    await enterField(tester, 'Amount', '120', index: 1);
    await confirmTrade(tester, expectedResults: 1);

    expect(tradeResults(), hasLength(1));
    expect(tradeResults().single.pid, tree.root.tid);
    expect(tradeResults().single.srAmount, d('50'));
    expect(tradeResults().single.rrAmount, d('120'));
  }, timeout: widgetTestTimeout);

  testWidgets(
    'Profit mode trades only the profitable canonical leaf',
    (tester) async {
      await pumpTrade(tester, [tree.tx3, tree.leaf], sourceId: 1);
      await showCustomBalance(tester);
      await enableTakeProfit(tester);
      await tester.tap(find.byTooltip('Use maximum amount'));
      await settleWidgets(tester);

      expect(amountFieldValue(tester), '249.388146364225265763');
      await chooseTargetCoin(tester);
      await enterField(tester, 'Amount', '1000', index: 1);
      await confirmTrade(tester, expectedResults: 1);

      expect(tradeResults(), hasLength(1));
      expect(tradeResults().single.pid, tree.root.tid);
      expect(tradeResults().single.srAmount, d('249.388146364225265763'));
      expect(tradeResults().single.rrAmount, d('1000'));
      expect(
        transactionRepository.get(tree.leaf.tid)!.statusEnum,
        TransactionStatus.closed,
      );
    },
    timeout: widgetTestTimeout,
  );

  testWidgets(
    'Profit mode is unavailable without a profitable canonical transaction',
    (tester) async {
      await pumpTrade(tester, [tree.tx3], sourceId: 2);
      await showCustomBalance(tester);

      expect(find.text('Take profit'), findsNothing);
    },
    timeout: widgetTestTimeout,
  );

  testWidgets(
    'Profit mode rejects a source amount above canonical profit',
    (tester) async {
      await pumpTrade(tester, [tree.leaf], sourceId: 1);
      await showCustomBalance(tester);
      await enableTakeProfit(tester);
      await chooseTargetCoin(tester);
      await enterField(tester, 'Amount', '500');
      await enterField(tester, 'Amount', '700', index: 1);
      await confirmTrade(tester);

      expect(tradeResults(), isEmpty);
      expect(transactionRepository.get(tree.leaf.tid), isNotNull);
    },
    timeout: widgetTestTimeout,
  );

  testWidgets('zero rate does not save children', (tester) async {
    await pumpTrade(tester, [tree.root], sourceId: 1);
    await chooseTargetCoin(tester);
    await enterField(tester, 'Rate', '0');
    await confirmTrade(tester);

    expect(tradeResults(), isEmpty);
  }, timeout: widgetTestTimeout);

  testWidgets('zero target amount does not save in Balance mode', (
    tester,
  ) async {
    await pumpTrade(tester, [tree.root], sourceId: 1);
    await chooseTargetCoin(tester);
    await showCustomBalance(tester);
    await enterField(tester, 'Amount', '50', index: 0);
    await enterField(tester, 'Amount', '0', index: 1);
    await confirmTrade(tester);

    expect(tradeResults(), isEmpty);
  }, timeout: widgetTestTimeout);
}
