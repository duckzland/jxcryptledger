import 'package:jxledger/app/root.dart';
import 'package:jxledger/core/decimal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/core/locator.dart';

import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/controller.dart';
import 'package:jxledger/features/transactions/dialogs/batch_trade.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/repository.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../faker/controllers.dart';
import '../../faker/runtime.dart';
import '../../support/ux.dart';
import '../../units/transactions/support.dart';

void main() {
  final locator = CoreLocator.getit;
  late TestRuntime runtime;
  late RatesControllerFaker rates;
  late TransactionsRepository transactionRepository;
  late TransactionsController transactionController;
  late TransactionsTreeFixture tree;

  List<TransactionsModel> tradeResults() => transactionRepository.extract().where((tx) => tx.rrId == 3).toList();

  setUp(() async {
    runtime = await bootTestRuntime();
    locator.registerSingleton<CryptosController>(CryptosControllerFaker());
    rates = RatesControllerFaker();
    locator.registerSingleton<RatesController>(rates);
    locator.registerSingleton<StateController>(StateControllerFaker());
    transactionRepository = TransactionsRepository()
      ..boxNameDefault = 'transactions_batch_trade_test'
      ..box = runtime.box<TransactionsModel>('transactions_batch_trade_test');
    transactionController = TransactionsController(transactionRepository);
    tree = TransactionsTreeFixture.complex();
    locator.registerSingleton<TransactionsController>(transactionController);
    await transactionRepository.box.replace(tree.transactions);
    transactionRepository.resetIndexes();
    transactionController.start();
  });

  tearDown(() async {
    transactionController.dispose();
    await runtime.dispose();
    locator.reset();
  });

  Future<void> pumpTrade(WidgetTester tester, List<TransactionsModel> txs, {int sourceId = 1}) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1100));
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        navigatorKey: rootNavigatorKey,
        theme: ThemeData(fontFamily: 'Inter'),
        home: Scaffold(
          body: TransactionsDialogsBatchTrade(srId: sourceId, transactions: txs, onSave: (error) {}),
        ),
      ),
    );
    await settleWidgets(tester);
  }

  Finder fieldByLabel(String label, {int index = 0}) {
    final decorators = find.byWidgetPredicate((w) => w is InputDecorator && w.decoration.labelText == label);
    return find.ancestor(of: decorators.at(index), matching: find.byType(TextField)).first;
  }

  String fieldText(WidgetTester tester, String label, {int index = 0}) =>
      tester.widget<TextField>(fieldByLabel(label, index: index)).controller!.text;

  Future<void> enterField(WidgetTester tester, String label, String value, {int index = 0}) async {
    await tester.enterText(fieldByLabel(label, index: index), value);
    await tester.pump(const Duration(milliseconds: 150));
    await settleWidgets(tester);
  }

  Future<void> chooseTargetCoin(WidgetTester tester) async {
    final coinField = fieldByLabel('Coin');
    await tester.ensureVisible(coinField);
    await tester.tap(coinField);
    await tester.enterText(coinField, 'EUR');
    await tester.pump(const Duration(milliseconds: 100));
    await settleWidgets(tester);

    final option = find.text('EUR (#3)');
    await tester.ensureVisible(option);
    await tester.tap(option);
    await settleWidgets(tester);
  }

  Future<void> toggleCustomAmount(WidgetTester tester, {required bool enable}) async {
    await tester.tap(find.byTooltip(enable ? 'Use custom amount' : 'Use auto amount'));
    await settleWidgets(tester);
  }

  Future<void> toggleTakeProfit(WidgetTester tester) async {
    await tester.tap(find.byWidgetPredicate((w) => w is Checkbox).first);
    await settleWidgets(tester);
  }

  Future<void> confirmTrade(WidgetTester tester, {int expectedResults = 0}) async {
    await tester.tap(find.text('Trade').first);
    await settleWidgets(tester);
    await tester.tap(find.text('Trade').last);
    await tester.pump();

    if (expectedResults > 0) {
      await waitForAsyncCondition(
        tester,
        () => tradeResults().length >= expectedResults,
        reason: 'Expected $expectedResults persisted trade results, got ${tradeResults().length}.',
      );
      await tester.pump(const Duration(milliseconds: 100));
    } else {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('UX visibility: mode toggles, notes panel, rate retrieval, and take-profit visibility', (tester) async {
    await pumpTrade(tester, [tree.leaf], sourceId: 1);

    // Profitable leaf displays Take Profit checkbox, notes panel starts hidden
    expect(find.text('Take profit'), findsOneWidget);
    expect(find.text('Trading Notes'), findsNothing);

    // Toggle Notes panel
    await tester.tap(find.byTooltip('Show Notes'));
    await settleWidgets(tester);
    expect(find.text('Trading Notes'), findsOneWidget);

    // Toggle Custom Amount mode
    await toggleCustomAmount(tester, enable: true);
    expect(find.byTooltip('Use auto amount'), findsOneWidget);

    // Retrieve current rate updates Rate field
    await chooseTargetCoin(tester);
    await tester.tap(find.byTooltip('Retrieve current rate'));
    await settleWidgets(tester);

    rates.storeRate(d('2.5'));
    await settleWidgets(tester);
    expect(fieldText(tester, 'Rate'), '2.5');
  }, timeout: widgetTestTimeout);

  testWidgets('Fractal precision: 30-digit rate clamps cleanly to 18 decimals across checked rows', (tester) async {
    await pumpTrade(tester, [tree.root, tree.tx3, tree.leaf], sourceId: 1);
    await chooseTargetCoin(tester);

    // Uncheck last row (tree.leaf)
    await tester.tap(find.byType(Checkbox).last);
    await settleWidgets(tester);

    const rateText = '0.123456789012345678901234567890';
    await enterField(tester, 'Rate', rateText);
    await confirmTrade(tester, expectedResults: 2);

    final rate = d(rateText);
    final results = tradeResults();
    expect(results, hasLength(2));

    final totalFrom = tree.root.balance + tree.tx3.balance;
    final expectedTotalTo = (totalFrom * rate).round(scale: 18);

    var actualTotalTo = CoreDecimal.zero;
    for (final tx in [tree.root, tree.tx3]) {
      final child = results.firstWhere((r) => r.pid == tx.tid);
      expect(child.srAmount, tx.balance);
      actualTotalTo += child.rrAmount;
      expect(transactionRepository.get(tx.tid)!.balance, CoreDecimal.zero);
    }

    expect(actualTotalTo, expectedTotalTo);
    // Unchecked row remains untouched
    expect(transactionRepository.get(tree.leaf.tid)!.balance, tree.leaf.balance);
  }, timeout: widgetTestTimeout);

  testWidgets('Fractal precision: Use Max consumes exact 18-decimal balance without dust', (tester) async {
    await pumpTrade(tester, [tree.maxRoot], sourceId: 1437);
    await toggleCustomAmount(tester, enable: true);
    await tester.tap(find.byTooltip('Use maximum amount'));
    await settleWidgets(tester);

    expect(fieldText(tester, 'Amount', index: 0), '0.127266191291089153');

    await chooseTargetCoin(tester);
    await enterField(tester, 'Amount', '0.98765432109876543212345', index: 1);
    await confirmTrade(tester, expectedResults: 1);

    final maxChild = tradeResults().single;
    expect(maxChild.srAmount, d('0.127266191291089153'));
    expect(maxChild.rrAmount, d('0.987654321098765432'));
    expect(transactionRepository.get(tree.maxRoot.tid)!.balance, CoreDecimal.zero);
  }, timeout: widgetTestTimeout);

  testWidgets('Fractal precision: prime-denominator split conserves exact 18-decimal sum', (tester) async {
    await pumpTrade(tester, [tree.root, tree.leaf], sourceId: 1);
    await chooseTargetCoin(tester);
    await toggleCustomAmount(tester, enable: true);
    await enterField(tester, 'Amount', '100', index: 0);
    await enterField(tester, 'Amount', '333.333333333333333333', index: 1);
    await confirmTrade(tester, expectedResults: 2);

    final splitResults = tradeResults();
    expect(splitResults, hasLength(2));
    expect(splitResults[0].srAmount + splitResults[1].srAmount, d('100'));
    expect(splitResults[0].rrAmount + splitResults[1].rrAmount, d('333.333333333333333333'));
  }, timeout: widgetTestTimeout);

  testWidgets('Validation guards: rejects over-profit, zero rate, and zero target amount', (tester) async {
    await pumpTrade(tester, [tree.leaf], sourceId: 1);
    await chooseTargetCoin(tester);
    // Rejects zero rate
    await enterField(tester, 'Rate', '0');
    await confirmTrade(tester);
    expect(tradeResults(), isEmpty);
    // Rejects zero result amount
    await enterField(tester, 'Rate', '2');
    await enterField(tester, 'Amount', '0', index: 1);
    await confirmTrade(tester);
    expect(tradeResults(), isEmpty);
    // Rejects source amount exceeding available profit
    await toggleTakeProfit(tester);
    await toggleCustomAmount(tester, enable: true);
    await enterField(tester, 'Amount', '999999', index: 0);
    await enterField(tester, 'Amount', '100', index: 1);
    await confirmTrade(tester);
    expect(tradeResults(), isEmpty);
  }, timeout: widgetTestTimeout);

  testWidgets('Reverse rate toggle inverts display rate while preserving trade result', (tester) async {
    await pumpTrade(tester, [tree.root], sourceId: 1);
    await chooseTargetCoin(tester);

    // Enter rate = 4 -> 8000 * 4 = 32,000
    await enterField(tester, 'Rate', '4');
    expect(fieldText(tester, 'Amount', index: 1), '32,000');

    // Hit reverse -> rate flips to 0.25 (1 To = 0.25 From), result remains 32,000
    await tester.tap(find.byTooltip('Reverse amount'));
    await settleWidgets(tester);

    expect(fieldText(tester, 'Rate'), '0.25');
    expect(fieldText(tester, 'Amount', index: 1), '32,000');

    await confirmTrade(tester, expectedResults: 1);
    final result = tradeResults().single;
    expect(result.srAmount, d('8000'));
    expect(result.rrAmount, d('32000'));
  }, timeout: widgetTestTimeout);

  testWidgets('Comma-formatted numbers (>= 1,000) parse cleanly in custom amount mode', (tester) async {
    await pumpTrade(tester, [tree.root], sourceId: 1);
    expect(fieldText(tester, 'Amount', index: 0), '8,000');

    await chooseTargetCoin(tester);
    await toggleCustomAmount(tester, enable: true);

    // Enter comma-formatted custom source & result amounts
    await enterField(tester, 'Amount', '1,250.123456789012345678', index: 0);
    await enterField(tester, 'Amount', '2,500.5', index: 1);
    await confirmTrade(tester, expectedResults: 1);

    final result = tradeResults().single;
    expect(result.srAmount, d('1250.123456789012345678'));
    expect(result.rrAmount, d('2500.5'));
    expect(transactionRepository.get(tree.root.tid)!.balance, d('6749.876543210987654322'));
  }, timeout: widgetTestTimeout);

  testWidgets('Partial take-profit keeps row active with recalculated remaining profit', (tester) async {
    // tree.tx26 has direct surplus profit: balance (833.3381) - rrAmount (807.46) = 25.8781
    await pumpTrade(tester, [tree.tx26], sourceId: 401);
    await toggleTakeProfit(tester);
    await toggleCustomAmount(tester, enable: true);
    await chooseTargetCoin(tester);

    // 1. Take partial profit (10 out of 25.8781) -> row stays active with 823.3381 balance & 15.8781 profit
    await enterField(tester, 'Amount', '10', index: 0);
    await enterField(tester, 'Amount', '20', index: 1);
    await confirmTrade(tester, expectedResults: 1);

    expect(transactionRepository.get(tree.tx26.tid)!.isTradable, isTrue);
    expect(transactionRepository.get(tree.tx26.tid)!.balance, d('823.3381'));
    expect(find.text('Take profit'), findsOneWidget);

    // 2. Switch back to auto mode (still in Take Profit) -> trades exact remaining 15.8781 profit, leaving 807.46 principal
    await toggleCustomAmount(tester, enable: false);
    expect(fieldText(tester, 'Amount', index: 0), '15.8781');

    await chooseTargetCoin(tester);
    await enterField(tester, 'Rate', '1');
    await confirmTrade(tester, expectedResults: 2);

    expect(tradeResults(), hasLength(2));
    expect(transactionRepository.get(tree.tx26.tid)!.balance, d('807.46'));
    expect(find.text('Take profit'), findsNothing);
  }, timeout: widgetTestTimeout);

  testWidgets('Trading notes metadata persists onto created child transactions', (tester) async {
    await pumpTrade(tester, [tree.root], sourceId: 1);
    await chooseTargetCoin(tester);
    await enterField(tester, 'Rate', '1.5');

    await tester.tap(find.byTooltip('Show Notes'));
    await settleWidgets(tester);
    await enterField(tester, 'Trading Notes', 'Rebalance batch #1');

    await confirmTrade(tester, expectedResults: 1);
    expect(tradeResults().single.meta['trading_notes'], 'Rebalance batch #1');
  }, timeout: widgetTestTimeout);
}
