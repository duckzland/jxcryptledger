import 'package:flutter/foundation.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/core/math.dart';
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
  const calc = TransactionCalculation();
  final locator = GetIt.instance;
  late TransactionsTestContext context;
  late TransactionsTreeFixture tree;

  setUp(() async {
    await locator.reset();
    locator.registerSingleton<RatesController>(_RatesController());
    context = await TransactionsTestContext.open(
      'transactions_calculations_test',
    );
    tree = TransactionsTreeFixture.complex();
    await context.seed(tree.transactions);
  });

  tearDown(() async {
    await context.close();
    await locator.reset();
  });

  group('spreadAmount and spreadByWeights', () {
    test('allocates canonical balances exactly and conserves the total', () {
      final txs = [tree.root, tree.tx3, tree.leaf];
      final amount = txs.fold<Decimal>(
        Decimal.zero,
        (sum, tx) => sum + tx.balance,
      );

      expect(calc.spreadAmount(amount, txs), {
        for (final tx in txs) tx.tid: tx.balance,
      });
    });

    test(
      'distributes equally and assigns the repeating remainder to the last tx',
      () {
        final txs = [tree.root, tree.tx3, tree.leaf];
        final weights = {for (final tx in txs) tx.tid: d('1')};

        expect(calc.spreadByWeights(d('100'), txs, weights), {
          tree.root.tid: d('33.333333333333333333'),
          tree.tx3.tid: d('33.333333333333333333'),
          tree.leaf.tid: d('33.333333333333333334'),
        });
      },
    );

    test(
      'ignores negative weights, unknown ids, and trailing zero weights',
      () {
        final txs = [tree.root, tree.tx3, tree.leaf, tree.tx1];
        final allocations = calc.spreadByWeights(d('200'), txs, {
          tree.root.tid: d('25'),
          tree.tx3.tid: d('-50'),
          tree.leaf.tid: d('75'),
          'not-in-tree': d('500'),
        });

        expect(allocations[tree.root.tid], d('50'));
        expect(allocations[tree.tx3.tid], Decimal.zero);
        expect(allocations[tree.leaf.tid], d('150'));
        expect(allocations[tree.tx1.tid], Decimal.zero);
        expect(allocations.containsKey('not-in-tree'), isFalse);
        expect(
          allocations.values.fold<Decimal>(
            Decimal.zero,
            (sum, value) => sum + value,
          ),
          d('200'),
        );
      },
    );

    test(
      'supports lazy inputs and returns zeros for zero weights or balances',
      () {
        final txs = [tree.root, tree.tx1];
        final lazyTxs = txs.where((tx) => tx.tid != tree.tx1.tid);

        expect(
          calc.spreadByWeights(d('100'), lazyTxs, {
            tree.root.tid: Decimal.zero,
            tree.tx1.tid: d('-10'),
          }),
          {tree.root.tid: Decimal.zero},
        );
        expect(calc.spreadAmount(d('100'), [tree.tx1, tree.tx2]), {
          tree.tx1.tid: Decimal.zero,
          tree.tx2.tid: Decimal.zero,
        });
        expect(calc.spreadAmount(d('100'), tree.transactions.take(0)), isEmpty);
      },
    );
  });

  group('balance and rate calculations', () {
    test('averages canonical exchange rates in either direction', () {
      final txs = [tree.tx1, tree.tx2];

      expect(
        calc.averageExchangedRate(txs),
        Math.divide(txs[0].rate + txs[1].rate, d('2')),
      );
      expect(
        calc.averageExchangedRate(txs, reverse: true),
        Math.divide(txs[0].reverseRate + txs[1].reverseRate, d('2')),
      );
      expect(calc.averageExchangedRate([]), Decimal.zero);
    });

    test('totals source amounts and balances from the canonical tree', () {
      expect(calc.totalSourceBalance(tree.transactions), d('8476.5049'));
      expect(calc.totalActiveSourceBalance(tree.transactions), d('5444.0753'));
      expect(calc.totalBalance(tree.transactions), d('8800.4198'));
      expect(calc.totalActiveBalance(tree.transactions), d('8800.4198'));
      expect(calc.totalFinalizedBalance(tree.transactions), Decimal.zero);
      expect(calc.totalCapitalAmount(tree.transactions), Decimal.zero);
      expect(calc.totalSourceBalance([]), Decimal.zero);
      expect(calc.totalBalance([]), Decimal.zero);
    });
  });

  group('profit and loss calculations', () {
    test(
      'separates profit, loss, and net P/L for canonical active branches',
      () {
        final txs = [tree.root, tree.tx3, tree.leaf];

        expect(calc.totalProfit(txs, Decimal.one), d('3971.4745'));
        expect(calc.totalLoss(txs, Decimal.one), d('-615.13'));
        expect(calc.totalProfitLoss(txs, Decimal.one), d('3356.3445'));
        expect(
          calc.totalProfitLoss(txs, Decimal.one, reverse: true),
          d('3356.3445'),
        );
        expect(
          calc.profitLossPercentage(txs, Decimal.one),
          Math.multiply(Math.divide(d('3356.3445'), d('5444.0753')), d('100')),
        );
        expect(calc.totalProfitLoss([], d('2')), Decimal.zero);
        expect(calc.profitLossPercentage([], d('2')), Decimal.zero);
      },
    );
  });

  group('capital and compounded P/L', () {
    test(
      'traces capital through the canonical tree with list and indexed inputs',
      () {
        final fromList = calc.totalCapitalUsed(
          tree.leaf,
          txs: tree.transactions,
        );
        final repository = context.repository;
        final indexedTree = repository.getIndexedRootMap()[tree.root.tid]!;
        final indexedParents = repository.getIndexedParentMap();
        final fromMap = calc.totalCapitalUsed(
          tree.leaf,
          txsMap: indexedTree,
          txsByParent: indexedParents,
        );

        expect(fromList, d('192.470190880382456583'));
        expect(fromMap, fromList);
        expect(
          calc.totalCapitalUsed(
            tree.root,
            txsMap: repository.getIndexedMap(),
            txsByParent: indexedParents,
          ),
          d('265.844397611520899192'),
        );
        expect(calc.totalCapitalUsed(tree.leaf), Decimal.zero);

        final missingParent = Map<String, TransactionsModel>.from(indexedTree)
          ..remove(tree.tx7.tid);
        expect(
          calc.totalCapitalUsed(tree.leaf, txsMap: missingParent),
          Decimal.zero,
        );
      },
    );

    test(
      'calculates compounded P/L and close target from the canonical tree',
      () {
        expect(
          TransactionsHelper.getCloseTargetParent(
            tree.leaf,
            txsMap: context.repository.getIndexedRootMap()[tree.root.tid],
          )?.tid,
          tree.root.tid,
        );
        expect(
          calc.totalCompoundedProfitLoss(
            tree.leaf,
            txsMap: context.repository.getIndexedRootMap()[tree.root.tid],
          ),
          d('249.388146364225265763'),
        );
      },
    );
  });

  group('performance report', () {
    test('profiles calculations with the canonical nine-transaction tree', () {
      final transactions = tree.transactions;
      final repository = context.repository;
      final root = tree.root;
      final leaf = tree.leaf;
      final rate = d('2.5');
      const warmups = 200;
      const repetitions = 2000;

      expect(transactions, hasLength(9));
      expect(transactions.first, same(root));
      expect(transactions.last, same(leaf));

      final results = <PerformanceResult>[];

      void record(String name, Object? Function() operation) {
        results.add(
          measure(name, operation, warmups: warmups, repetitions: repetitions),
        );
      }

      record(
        'spreadAmount',
        () => calc.spreadAmount(d('100000'), transactions),
      );
      record(
        'averageExchangedRate',
        () => calc.averageExchangedRate(transactions),
      );
      record(
        'averageExchangedRate(reverse)',
        () => calc.averageExchangedRate(transactions, reverse: true),
      );
      record('totalSourceBalance', () => calc.totalSourceBalance(transactions));
      record(
        'totalSourceBalance(shrinkPartial)',
        () => calc.totalSourceBalance(transactions, shrinkPartial: true),
      );
      record(
        'totalActiveSourceBalance',
        () => calc.totalActiveSourceBalance(transactions),
      );
      record('totalBalance', () => calc.totalBalance(transactions));
      record('totalActiveBalance', () => calc.totalActiveBalance(transactions));
      record(
        'totalFinalizedBalance',
        () => calc.totalFinalizedBalance(transactions),
      );
      record('totalProfitLoss', () => calc.totalProfitLoss(transactions, rate));
      record('totalProfit', () => calc.totalProfit(transactions, rate));
      record('totalLoss', () => calc.totalLoss(transactions, rate));
      record(
        'profitLossPercentage',
        () => calc.profitLossPercentage(transactions, rate),
      );
      record(
        'totalCapitalUsed(leaf)',
        () => calc.totalCapitalUsed(
          leaf,
          txsMap: repository.getIndexedRootMap()[root.tid],
          txsByParent: repository.getIndexedParentMap(),
        ),
      );
      record(
        'totalCapitalUsed(root)',
        () => calc.totalCapitalUsed(
          root,
          txsMap: repository.getIndexedMap(),
          txsByParent: repository.getIndexedParentMap(),
        ),
      );
      record('totalCapitalUsed(all transactions)', () {
        var total = Decimal.zero;
        for (final tx in transactions) {
          total += calc.totalCapitalUsed(
            tx,
            txsMap: repository.getIndexedRootMap()[tx.isRoot ? tx.tid : tx.rid],
            txsByParent: repository.getIndexedParentMap(),
          );
        }
        return total;
      });

      reportPerformance(
        'Transaction calculations (${transactions.length} canonical transactions)',
        results,
      );
    });
  });
}
