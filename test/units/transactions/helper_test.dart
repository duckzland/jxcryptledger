import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/helper.dart';
import 'package:jxledger/features/transactions/model.dart';

import '../../faker/controllers.dart';
import 'support.dart';

void main() {
  final List<PerformanceResult> report = [];
  final locator = GetIt.instance;
  late TransactionsTestContext context;
  late TransactionsTreeFixture tree;

  setUp(() async {
    await locator.reset();
    locator.registerSingleton<RatesController>(RatesControllerFaker());
    context = await TransactionsTestContext.open('transactions_helper_test');
    tree = TransactionsTreeFixture.complex();
    await context.seed(tree.transactions);
  });

  tearDown(() async {
    await context.close();
    await locator.reset();
  });

  tearDownAll(() {
    if (report.isNotEmpty) {
      reportPerformance('Transaction Helper Test', report);
    }
  });

  group('getCloseTargetParent', () {
    test('returns null for roots and when no transaction index is provided', () {
      expect(TransactionsHelper.getCloseTargetParent(tree.root, txsMap: context.repository.getIndexedMap()), isNull);
      expect(TransactionsHelper.getCloseTargetParent(tree.leaf), isNull);
      report.add(measure('getCloseTargetParent', () => TransactionsHelper.getCloseTargetParent(tree.leaf)));
    });

    test('finds the canonical leaf close target from indexed and raw data', () {
      expect(TransactionsHelper.getCloseTargetParent(tree.leaf, txsMap: context.repository.getIndexedMap())?.tid, tree.root.tid);
      expect(TransactionsHelper.getCloseTargetParent(tree.leaf, txs: tree.transactions)?.tid, tree.root.tid);
    });

    test('returns null when the ancestor chain is incomplete or has no target', () {
      final missingParent = Map<String, TransactionsModel>.from(context.repository.getIndexedMap())..remove(tree.tx7.tid);

      expect(TransactionsHelper.getCloseTargetParent(tree.leaf, txsMap: missingParent), isNull);
      expect(TransactionsHelper.getCloseTargetParent(tree.tx1, txsMap: context.repository.getIndexedMap()), isNull);
    });

    test('handles the root sentinel without throwing', () {
      expect(TransactionsHelper.getCloseTargetParent(tree.root, txsMap: context.repository.getIndexedMap()), isNull);
    });
  });

  group('tree collection', () {
    test('repository indexes contain the canonical root and hierarchy', () {
      expect(context.repository.getIndexedMap(), hasLength(tree.transactions.length));
      expect(context.repository.getIndexedParentMap()[tree.root.tid]?.map((tx) => tx.tid), [tree.tx1.tid]);
      expect(context.repository.getIndexedRootMap()[tree.root.tid]?[tree.root.tid], same(tree.root));

      final expectedRootTreeCount = tree.transactions.where((tx) => tx.tid == tree.root.tid || tx.rid == tree.root.tid).length;
      expect(context.repository.getIndexedRootMap()[tree.root.tid]?.length, expectedRootTreeCount);
    });

    test('collects roots, descendants, and terminal leaves from repository indexes', () {
      expect(TransactionsHelper.collectAllRoots(rtxsMap: context.repository.getIndexedRootMap()).map((tx) => tx.tid), [
        tree.root.tid,
        tree.maxRoot.tid,
        tree.tx10.tid,
        tree.tx17.tid,
        tree.tx21.tid,
        tree.tx25.tid,
        tree.tx28.tid,
        tree.tx30.tid,
      ]);
      expect(
        TransactionsHelper.collectRootTreeLeaves(tree.root, txsMap: context.repository.getIndexedMap()).map((tx) => tx.tid),
        tree.transactions.where((tx) => tx.rid == tree.root.tid).map((tx) => tx.tid),
      );
      expect(
        TransactionsHelper.collectAllLeaves(tree.root, ctxsMap: context.repository.getIndexedParentMap()).map((tx) => tx.tid),
        tree.transactions.where((tx) => tx.rid == tree.root.tid).map((tx) => tx.tid),
      );
      expect(TransactionsHelper.collectTerminalLeaves(tree.root, ctxsMap: context.repository.getIndexedParentMap()).map((tx) => tx.tid), [
        tree.leaf.tid,
      ]);
      expect(
        TransactionsHelper.collectAllTerminalLeaves(
          txsMap: context.repository.getIndexedMap(),
          ctxsMap: context.repository.getIndexedParentMap(),
        ).map((tx) => tx.tid),
        [
          tree.leaf.tid,
          tree.tx16.tid,
          tree.tx20.tid,
          tree.tx24.tid,
          tree.tx27.tid,
          tree.tx29.tid,
          tree.tx35.tid, // <-- Moved here (terminal leaves)
          tree.tx36.tid, // <-- Moved here (terminal leaves)
        ],
      );

      report.add(measure('collectAllRoots', () => TransactionsHelper.collectAllRoots(rtxsMap: context.repository.getIndexedRootMap())));
      report.add(
        measure(
          'collectRootTreeLeaves',
          () => TransactionsHelper.collectRootTreeLeaves(tree.root, txsMap: context.repository.getIndexedMap()),
        ),
      );
      report.add(
        measure(
          'collectAllLeaves',
          () => TransactionsHelper.collectAllLeaves(tree.root, ctxsMap: context.repository.getIndexedParentMap()),
        ),
      );
      report.add(
        measure(
          'collectTerminalLeaves',
          () => TransactionsHelper.collectTerminalLeaves(tree.root, ctxsMap: context.repository.getIndexedParentMap()),
        ),
      );

      report.add(
        measure(
          'collectAllTerminalLeaves',
          () => TransactionsHelper.collectAllTerminalLeaves(
            txsMap: context.repository.getIndexedMap(),
            ctxsMap: context.repository.getIndexedParentMap(),
          ),
        ),
      );
    });

    test('supports raw transaction lists and empty inputs', () {
      expect(TransactionsHelper.collectAllRoots(txs: tree.transactions).map((tx) => tx.tid), [
        tree.root.tid,
        tree.maxRoot.tid,
        tree.tx10.tid,
        tree.tx17.tid,
        tree.tx21.tid,
        tree.tx25.tid,
        tree.tx28.tid,
        tree.tx30.tid,
      ]);
      expect(TransactionsHelper.collectTerminalLeaves(tree.root, txs: tree.transactions).map((tx) => tx.tid), [tree.leaf.tid]);
      expect(TransactionsHelper.collectAllRoots(), isEmpty);
      expect(TransactionsHelper.collectRootTreeLeaves(tree.root), isEmpty);
      expect(TransactionsHelper.collectAllTerminalLeaves(), isEmpty);
    });
  });

  group('collectInBetweenLeaves', () {
    test('collects the canonical ancestor path up to the requested endpoint', () {
      expect(
        TransactionsHelper.collectInBetweenLeaves(tree.leaf, tree.root, txsMap: context.repository.getIndexedMap()).map((tx) => tx.tid),
        [tree.tx7.tid, tree.tx6.tid, tree.tx5.tid, tree.tx4.tid, tree.tx3.tid, tree.tx2.tid, tree.tx1.tid, tree.root.tid],
      );
      expect(TransactionsHelper.collectInBetweenLeaves(tree.leaf, tree.tx3, txs: tree.transactions).map((tx) => tx.tid), [
        tree.tx7.tid,
        tree.tx6.tid,
        tree.tx5.tid,
        tree.tx4.tid,
        tree.tx3.tid,
      ]);

      report.add(
        measure('collectInBetweenLeaves', () => TransactionsHelper.collectInBetweenLeaves(tree.leaf, tree.tx3, txs: tree.transactions)),
      );
    });

    test('stops safely at roots, missing ancestors, and absent transaction data', () {
      final missingParent = Map<String, TransactionsModel>.from(context.repository.getIndexedMap())..remove(tree.tx7.tid);

      expect(TransactionsHelper.collectInBetweenLeaves(tree.root, tree.root, txsMap: context.repository.getIndexedMap()), isEmpty);
      expect(TransactionsHelper.collectInBetweenLeaves(tree.leaf, tree.root, txsMap: missingParent), isEmpty);
      expect(TransactionsHelper.collectInBetweenLeaves(tree.leaf, tree.root), isEmpty);
    });
  });

  group('getLeaf', () {
    test('returns direct children and handles terminal nodes', () {
      expect(TransactionsHelper.getLeaf(tree.root, ctxsMap: context.repository.getIndexedParentMap()).map((tx) => tx.tid), [tree.tx1.tid]);
      expect(TransactionsHelper.getLeaf(tree.tx3, txsMap: context.repository.getIndexedMap()).map((tx) => tx.tid), [tree.tx4.tid]);
      expect(TransactionsHelper.getLeaf(tree.leaf, ctxsMap: context.repository.getIndexedParentMap()), isEmpty);

      report.add(measure('getLeaf', () => TransactionsHelper.getLeaf(tree.root, ctxsMap: context.repository.getIndexedParentMap())));
    });
  });

  test('profiles descendant collection from repository indexes', () {
    final expectedDescendantsCount = tree.transactions.where((tx) => tx.rid == tree.root.tid).length;
    expect(
      TransactionsHelper.collectAllLeaves(tree.root, ctxsMap: context.repository.getIndexedParentMap()),
      hasLength(expectedDescendantsCount),
    );
    report.add(
      measure('collectAllLeaves', () => TransactionsHelper.collectAllLeaves(tree.root, ctxsMap: context.repository.getIndexedParentMap())),
    );
  });
}
