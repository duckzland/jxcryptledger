import 'package:flutter/foundation.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/core/decimal.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/calculations.dart';
import 'package:jxledger/features/transactions/helper.dart';
import 'package:jxledger/features/transactions/model.dart';

import 'support.dart';

class _RatesController extends ChangeNotifier implements RatesController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final List<PerformanceResult> report = [];
  const calc = TransactionCalculation();
  final locator = GetIt.instance;
  late TransactionsTestContext context;
  late TransactionsTreeFixture tree;

  setUp(() async {
    await locator.reset();
    locator.registerSingleton<RatesController>(_RatesController());
    context = await TransactionsTestContext.open('transactions_calculations_test');
    tree = TransactionsTreeFixture.complex();
    await context.seed(tree.transactions);
  });

  tearDown(() async {
    await context.close();
    await locator.reset();
  });

  tearDownAll(() {
    if (report.isNotEmpty) {
      reportPerformance('Transaction Calculation Test', report);
    }
  });

  group('spreadAmount and spreadByWeights', () {
    test('allocates canonical balances exactly and conserves the total', () {
      final txs = [tree.root, tree.tx3, tree.leaf];
      final amount = txs.fold<CoreDecimal>(CoreDecimal.zero, (sum, tx) => sum + tx.balance);

      expect(calc.spreadAmount(amount, txs), {for (final tx in txs) tx.tid: tx.balance});

      report.add(measure('spreadAmount', () => calc.spreadAmount(amount, txs)));
    });

    test('distributes equally and assigns the repeating remainder to the last tx', () {
      final txs = [tree.root, tree.tx3, tree.leaf];
      final weights = {for (final tx in txs) tx.tid: d('1')};

      expect(calc.spreadByWeights(d('100'), txs, weights), {
        tree.root.tid: d('33.333333333333333333'),
        tree.tx3.tid: d('33.333333333333333333'),
        tree.leaf.tid: d('33.333333333333333334'),
      });

      report.add(measure('spreadByWeight', () => calc.spreadByWeights(d('100'), txs, weights)));
    });

    test('ignores negative weights, unknown ids, and trailing zero weights', () {
      final txs = [tree.root, tree.tx3, tree.leaf, tree.tx1];
      final allocations = calc.spreadByWeights(d('200'), txs, {
        tree.root.tid: d('25'),
        tree.tx3.tid: d('-50'),
        tree.leaf.tid: d('75'),
        'not-in-tree': d('500'),
      });

      expect(allocations[tree.root.tid], d('50'));
      expect(allocations[tree.tx3.tid], CoreDecimal.zero);
      expect(allocations[tree.leaf.tid], d('150'));
      expect(allocations[tree.tx1.tid], CoreDecimal.zero);
      expect(allocations.containsKey('not-in-tree'), isFalse);
      expect(allocations.values.fold<CoreDecimal>(CoreDecimal.zero, (sum, value) => sum + value), d('200'));
    });

    test('supports lazy inputs and returns zeros for zero weights or balances', () {
      final txs = [tree.root, tree.tx1];
      final lazyTxs = txs.where((tx) => tx.tid != tree.tx1.tid);

      expect(calc.spreadByWeights(d('100'), lazyTxs, {tree.root.tid: CoreDecimal.zero, tree.tx1.tid: d('-10')}), {
        tree.root.tid: CoreDecimal.zero,
      });
      expect(calc.spreadAmount(d('100'), [tree.tx1, tree.tx2]), {tree.tx1.tid: CoreDecimal.zero, tree.tx2.tid: CoreDecimal.zero});
      expect(calc.spreadAmount(d('100'), tree.transactions.take(0)), isEmpty);
    });
  });

  group('balance and rate calculations', () {
    test('averages canonical exchange rates in either direction', () {
      final txs = [tree.tx1, tree.tx2];

      final expectedForward = ((txs[0].rate + txs[1].rate) / d('2')).toDouble();
      final expectedReverse = ((txs[0].reverseRate + txs[1].reverseRate) / d('2')).toDouble();

      expect(calc.averageExchangedRate(txs).toDouble(), closeTo(expectedForward, 1e-12));
      expect(calc.averageExchangedRate(txs, reverse: true).toDouble(), closeTo(expectedReverse, 1e-12));
      expect(calc.averageExchangedRate([]), CoreDecimal.zero);

      report.add(measure('averageExchangedRate', () => calc.averageExchangedRate(txs)));
    });

    test('totals source amounts and balances from the canonical tree', () {
      expect(calc.totalSourceBalance(tree.transactions), d('56071.721401014921620106'));
      expect(calc.totalActiveSourceBalance(tree.transactions), d('45707.345517214921620106'));
      expect(calc.totalBalance(tree.transactions), d('57264.691495191291089153'));
      expect(calc.totalActiveBalance(tree.transactions), d('57264.691495191291089153'));
      expect(calc.totalFinalizedBalance(tree.transactions), CoreDecimal.zero);
      expect(calc.totalCapitalAmount(tree.transactions), CoreDecimal.zero);
      expect(calc.totalSourceBalance([]), CoreDecimal.zero);
      expect(calc.totalBalance([]), CoreDecimal.zero);

      report.add(measure('totalSourceBalance', () => calc.totalSourceBalance(tree.transactions)));
      report.add(measure('totalActiveSourceBalance', () => calc.totalActiveSourceBalance(tree.transactions)));
      report.add(measure('totalBalance', () => calc.totalBalance(tree.transactions)));
      report.add(measure('totalActiveBalance', () => calc.totalActiveBalance(tree.transactions)));
      report.add(measure('totalFinalizedBalance', () => calc.totalFinalizedBalance(tree.transactions)));
      report.add(measure('totalCapitalAmount', () => calc.totalCapitalAmount(tree.transactions)));
    });

    test('calculates returned balances across closed branches', () {
      expect(calc.totalReturnedBalances([]), isEmpty);

      // Case #7 (tx30–tx36): tx35 (closed) returns 1100; tx33 gets its exact 600 deficit
      // (784 + 600 = 1384 children srAmount sum) and remaining 500 goes to tx31.
      expect(calc.totalReturnedBalances(tree.transactions), {tree.tx33.tid: d('600'), tree.tx31.tid: d('500')});

      // Closing Case #1 leaf (tx8) additionally returns 641.0698 to tx0
      final closedLeaf = tree.leaf.copyWith(status: 3, balance: CoreDecimal.zero);
      final updatedTxs = [
        for (final tx in tree.transactions)
          if (tx.tid == closedLeaf.tid) closedLeaf else tx,
      ];

      expect(calc.totalReturnedBalances(updatedTxs), {tree.root.tid: d('641.0698'), tree.tx33.tid: d('600'), tree.tx31.tid: d('500')});

      report.add(measure('totalReturnedBalances', () => calc.totalReturnedBalances(updatedTxs)));
    });
  });

  group('profit and loss calculations', () {
    test('separates profit, loss, and net P/L for canonical active branches', () {
      final txs = [tree.root, tree.tx3, tree.leaf];

      expect(calc.totalProfit(txs, CoreDecimal.one), d('3971.4745'));
      expect(calc.totalLoss(txs, CoreDecimal.one), d('-615.13'));
      expect(calc.totalProfitLoss(txs, CoreDecimal.one), d('3356.3445'));
      expect(calc.totalProfitLoss(txs, CoreDecimal.one, reverse: true), d('3356.3445'));
      expect(calc.profitLossPercentage(txs, CoreDecimal.one), ((d('3356.3445') / d('5444.0753')) * d('100')));
      expect(calc.totalProfitLoss([], d('2')), CoreDecimal.zero);
      expect(calc.profitLossPercentage([], d('2')), CoreDecimal.zero);

      report.add(measure('totalProfit', () => calc.totalProfit(txs, CoreDecimal.one)));
      report.add(measure('totalLoss', () => calc.totalLoss(txs, CoreDecimal.one)));
      report.add(measure('totalProfitLoss', () => calc.totalProfitLoss(txs, CoreDecimal.one)));
      report.add(measure('totalProfitLossPercentage', () => calc.profitLossPercentage([], d('2'))));
    });
  });

  group('capital and compounded P/L', () {
    test('traces capital through the canonical tree with list and indexed inputs', () {
      final fromList = calc.totalCapitalUsed(tree.leaf, txs: tree.transactions);
      final repository = context.repository;
      final indexedTree = repository.getIndexedRootMap()[tree.root.tid]!;
      final indexedParents = repository.getIndexedParentMap();
      final fromMap = calc.totalCapitalUsed(tree.leaf, txsMap: indexedTree, txsByParent: indexedParents);

      expect(fromList, d('106.494397611520899192'));
      expect(fromMap, fromList);
      expect(
        calc.totalCapitalUsed(tree.root, txsMap: repository.getIndexedMap(), txsByParent: indexedParents),
        d('265.844397611520899192'),
      );

      expect(calc.totalCapitalUsed(tree.leaf), CoreDecimal.zero);

      final missingParent = Map<String, TransactionsModel>.from(indexedTree)..remove(tree.tx7.tid);
      expect(calc.totalCapitalUsed(tree.leaf, txsMap: missingParent), CoreDecimal.zero);

      report.add(
        measure(
          'totalCapitalUsed',
          () => calc.totalCapitalUsed(tree.root, txsMap: repository.getIndexedMap(), txsByParent: indexedParents),
        ),
      );
    });

    test('calculates compounded P/L and close target from the canonical tree', () {
      expect(
        TransactionsHelper.getCloseTargetParent(tree.leaf, txsMap: context.repository.getIndexedRootMap()[tree.root.tid])?.tid,
        tree.root.tid,
      );
      expect(
        calc.totalCompoundedProfitLoss(tree.leaf, txsMap: context.repository.getIndexedRootMap()[tree.root.tid]),
        d('249.388146364225265763'),
      );

      report.add(
        measure(
          'totalCompoundedProfitLoss',
          () => calc.totalCompoundedProfitLoss(tree.leaf, txsMap: context.repository.getIndexedRootMap()[tree.root.tid]),
        ),
      );
    });

    test('excludes realized profit exchanged into a new leaf asset while preserving principal capital', () {
      final fromList = calc.totalCapitalUsed(tree.tx16, txs: tree.transactions);
      final repository = context.repository;
      final indexedTree = repository.getIndexedRootMap()[tree.tx10.tid]!;
      final indexedParents = repository.getIndexedParentMap();
      final fromMap = calc.totalCapitalUsed(tree.tx16, txsMap: indexedTree, txsByParent: indexedParents);

      // Take-profit leaf uses 0 capital
      expect(fromList, CoreDecimal.zero);
      expect(fromMap, CoreDecimal.zero);

      // Principal-consuming parent (tx15) and root (tx10) still report exact non-zero capital used
      expect(calc.totalCapitalUsed(tree.tx15, txsMap: indexedTree, txsByParent: indexedParents), d('0.772317'));
      expect(calc.totalCapitalUsed(tree.tx10, txsMap: repository.getIndexedMap(), txsByParent: indexedParents), d('0.772317'));
    });

    test('calculates capital used accurately across take-profit and active position edge cases', () {
      final repository = context.repository;
      final indexedRoots = repository.getIndexedRootMap();
      final indexedParents = repository.getIndexedParentMap();
      final indexedAll = repository.getIndexedMap();

      expect(calc.totalCapitalUsed(tree.tx16, txs: tree.transactions), CoreDecimal.zero);
      expect(calc.totalCapitalUsed(tree.tx16, txsMap: indexedRoots[tree.tx10.tid]!, txsByParent: indexedParents), CoreDecimal.zero);
      expect(calc.totalCapitalUsed(tree.tx15, txsMap: indexedRoots[tree.tx10.tid]!, txsByParent: indexedParents), d('0.772317'));
      expect(calc.totalCapitalUsed(tree.tx10, txsMap: indexedAll, txsByParent: indexedParents), d('0.772317'));

      expect(calc.totalCapitalUsed(tree.tx20, txs: tree.transactions), CoreDecimal.zero);
      expect(
        calc.totalCapitalUsed(tree.tx19, txsMap: indexedRoots[tree.tx17.tid]!, txsByParent: indexedParents),
        d('491.3944502985598876'),
      );

      expect(calc.totalCapitalUsed(tree.tx24, txs: tree.transactions), CoreDecimal.zero);
      expect(calc.totalCapitalUsed(tree.tx23, txsMap: indexedRoots[tree.tx21.tid]!, txsByParent: indexedParents), d('1000'));

      expect(calc.totalCapitalUsed(tree.tx27, txs: tree.transactions), CoreDecimal.zero);
      expect(calc.totalCapitalUsed(tree.tx26, txsMap: indexedRoots[tree.tx25.tid]!, txsByParent: indexedParents), d('10'));

      expect(calc.totalCapitalUsed(tree.tx29, txs: tree.transactions), d('946.184927994380049174'));
      expect(
        calc.totalCapitalUsed(tree.tx29, txsMap: indexedRoots[tree.tx28.tid]!, txsByParent: indexedParents),
        d('946.184927994380049174'),
      );
    });
  });
}
