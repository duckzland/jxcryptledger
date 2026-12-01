import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/helper.dart';
import 'package:jxledger/features/transactions/model.dart';

import 'support.dart';

class _RatesController extends ChangeNotifier implements RatesController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final locator = GetIt.instance;
  late TransactionsTestContext context;
  late TransactionsTreeFixture tree;

  setUp(() async {
    await locator.reset();
    locator.registerSingleton<RatesController>(_RatesController());
    context = await TransactionsTestContext.open('transactions_helper_test');
    tree = TransactionsTreeFixture.complex();
    await context.seed(tree.transactions);
  });

  tearDown(() async {
    await context.close();
    await locator.reset();
  });

  group('getCloseTargetParent', () {
    test(
      'returns null for roots and when no transaction index is provided',
      () {
        expect(
          TransactionsHelper.getCloseTargetParent(
            tree.root,
            txsMap: context.repository.getIndexedMap(),
          ),
          isNull,
        );
        expect(TransactionsHelper.getCloseTargetParent(tree.leaf), isNull);
      },
    );

    test('finds the canonical leaf close target from indexed and raw data', () {
      expect(
        TransactionsHelper.getCloseTargetParent(
          tree.leaf,
          txsMap: context.repository.getIndexedMap(),
        )?.tid,
        tree.root.tid,
      );
      expect(
        TransactionsHelper.getCloseTargetParent(
          tree.leaf,
          txs: tree.transactions,
        )?.tid,
        tree.root.tid,
      );
    });

    test(
      'returns null when the ancestor chain is incomplete or has no target',
      () {
        final missingParent = Map<String, TransactionsModel>.from(
          context.repository.getIndexedMap(),
        )..remove(tree.tx7.tid);

        expect(
          TransactionsHelper.getCloseTargetParent(
            tree.leaf,
            txsMap: missingParent,
          ),
          isNull,
        );
        expect(
          TransactionsHelper.getCloseTargetParent(
            tree.tx1,
            txsMap: context.repository.getIndexedMap(),
          ),
          isNull,
        );
      },
    );

    test('handles the root sentinel without throwing', () {
      expect(
        TransactionsHelper.getCloseTargetParent(
          tree.root,
          txsMap: context.repository.getIndexedMap(),
        ),
        isNull,
      );
    });
  });

  group('tree collection', () {
    test('repository indexes contain the canonical root and hierarchy', () {
      expect(
        context.repository.getIndexedMap(),
        hasLength(tree.transactions.length),
      );
      expect(
        context.repository.getIndexedParentMap()[tree.root.tid]?.map(
          (tx) => tx.tid,
        ),
        [tree.tx1.tid],
      );
      expect(
        context.repository.getIndexedRootMap()[tree.root.tid]?[tree.root.tid],
        same(tree.root),
      );
      expect(
        context.repository.getIndexedRootMap()[tree.root.tid]?.length,
        tree.transactions.length,
      );
    });

    test(
      'collects roots, descendants, and terminal leaves from repository indexes',
      () {
        expect(
          TransactionsHelper.collectAllRoots(
            rootMap: context.repository.getIndexedRootMap(),
          ).map((tx) => tx.tid),
          [tree.root.tid],
        );
        expect(
          TransactionsHelper.collectRootTreeLeaves(
            tree.root,
            txsMap: context.repository.getIndexedMap(),
          ).map((tx) => tx.tid),
          tree.transactions.skip(1).map((tx) => tx.tid),
        );
        expect(
          TransactionsHelper.collectAllLeaves(
            tree.root,
            childrenMap: context.repository.getIndexedParentMap(),
          ).map((tx) => tx.tid),
          tree.transactions.skip(1).map((tx) => tx.tid),
        );
        expect(
          TransactionsHelper.collectTerminalLeaves(
            tree.root,
            childrenMap: context.repository.getIndexedParentMap(),
          ).map((tx) => tx.tid),
          [tree.leaf.tid],
        );
        expect(
          TransactionsHelper.collectAllTerminalLeaves(
            txsMap: context.repository.getIndexedMap(),
            childrenMap: context.repository.getIndexedParentMap(),
          ).map((tx) => tx.tid),
          [tree.leaf.tid],
        );
      },
    );

    test('supports raw transaction lists and empty inputs', () {
      expect(
        TransactionsHelper.collectAllRoots(
          txs: tree.transactions,
        ).map((tx) => tx.tid),
        [tree.root.tid],
      );
      expect(
        TransactionsHelper.collectTerminalLeaves(
          tree.root,
          txs: tree.transactions,
        ).map((tx) => tx.tid),
        [tree.leaf.tid],
      );
      expect(TransactionsHelper.collectAllRoots(), isEmpty);
      expect(TransactionsHelper.collectRootTreeLeaves(tree.root), isEmpty);
      expect(TransactionsHelper.collectAllTerminalLeaves(), isEmpty);
    });
  });

  group('collectInBetweenLeaves', () {
    test(
      'collects the canonical ancestor path up to the requested endpoint',
      () {
        expect(
          TransactionsHelper.collectInBetweenLeaves(
            tree.leaf,
            tree.root,
            txsMap: context.repository.getIndexedMap(),
          ).map((tx) => tx.tid),
          [
            tree.tx7.tid,
            tree.tx6.tid,
            tree.tx5.tid,
            tree.tx4.tid,
            tree.tx3.tid,
            tree.tx2.tid,
            tree.tx1.tid,
            tree.root.tid,
          ],
        );
        expect(
          TransactionsHelper.collectInBetweenLeaves(
            tree.leaf,
            tree.tx3,
            txs: tree.transactions,
          ).map((tx) => tx.tid),
          [
            tree.tx7.tid,
            tree.tx6.tid,
            tree.tx5.tid,
            tree.tx4.tid,
            tree.tx3.tid,
          ],
        );
      },
    );

    test(
      'stops safely at roots, missing ancestors, and absent transaction data',
      () {
        final missingParent = Map<String, TransactionsModel>.from(
          context.repository.getIndexedMap(),
        )..remove(tree.tx7.tid);

        expect(
          TransactionsHelper.collectInBetweenLeaves(
            tree.root,
            tree.root,
            txsMap: context.repository.getIndexedMap(),
          ),
          isEmpty,
        );
        expect(
          TransactionsHelper.collectInBetweenLeaves(
            tree.leaf,
            tree.root,
            txsMap: missingParent,
          ),
          isEmpty,
        );
        expect(
          TransactionsHelper.collectInBetweenLeaves(tree.leaf, tree.root),
          isEmpty,
        );
      },
    );
  });

  group('getLeaf', () {
    test('returns direct children and handles terminal nodes', () {
      expect(
        TransactionsHelper.getLeaf(
          tree.root,
          childrenMap: context.repository.getIndexedParentMap(),
        ).map((tx) => tx.tid),
        [tree.tx1.tid],
      );
      expect(
        TransactionsHelper.getLeaf(
          tree.tx3,
          txsMap: context.repository.getIndexedMap(),
        ).map((tx) => tx.tid),
        [tree.tx4.tid],
      );
      expect(
        TransactionsHelper.getLeaf(
          tree.leaf,
          childrenMap: context.repository.getIndexedParentMap(),
        ),
        isEmpty,
      );
    });
  });

  test('profiles descendant collection from repository indexes', () {
    final result = measure(
      'collectAllLeaves',
      () => TransactionsHelper.collectAllLeaves(
        tree.root,
        childrenMap: context.repository.getIndexedParentMap(),
      ),
      warmups: 20,
      repetitions: 200,
    );

    expect(
      TransactionsHelper.collectAllLeaves(
        tree.root,
        childrenMap: context.repository.getIndexedParentMap(),
      ),
      hasLength(tree.transactions.length - 1),
    );
    reportPerformance('Transaction helpers', [result]);
  });
}
