import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/core/decimal.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/batch/ops.dart';
import 'package:jxledger/features/transactions/calculations.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/repository.dart';

import '../../faker/controllers.dart';
import 'support.dart';

void main() {
  final locator = GetIt.instance;
  final List<PerformanceResult> report = [];
  late TransactionsTestContext context;
  late TransactionsRepository repository;
  late TransactionsTreeFixture tree;

  setUp(() async {
    await locator.reset();
    locator.registerSingleton<RatesController>(RatesControllerFaker());
    context = await TransactionsTestContext.open('transactions_basic_test');
    repository = context.repository;
    tree = TransactionsTreeFixture.complex();
    await context.seed(tree.transactions);
  });

  tearDown(() async {
    await context.close();
    await locator.reset();
  });

  tearDownAll(() {
    if (report.isNotEmpty) {
      reportPerformance('Transaction Basic Test', report);
    }
  });

  group('model creation', () {
    TransactionsModel model({
      String tid = 'model-valid',
      String rid = '0',
      String pid = '0',
      String srAmount = '100',
      int srId = 1,
      String rrAmount = '100',
      int rrId = 2,
      String balance = '100',
      int status = 1,
      int? timestamp,
    }) => TransactionsModel(
      tid: tid,
      rid: rid,
      pid: pid,
      srAmount: d(srAmount),
      srId: srId,
      rrAmount: d(rrAmount),
      rrId: rrId,
      balance: d(balance),
      status: status,
      closable: false,
      timestamp: timestamp ?? DateTime.now().toUtc().microsecondsSinceEpoch - 1000,
      meta: const {},
    );

    test('normalizes crypto amounts to 18 decimal places', () {
      final tx = model(
        tid: 'precision-limited',
        srAmount: '0.127266191291089153004429207673135602572699339075740039250169142912',
        rrAmount: '0.127266191291089153004429207673135602572699339075740039250169142912',
        balance: '0.000000000000000000004429207673135602572699339075740039250169142912',
      );

      expect(tx.srAmount, d('0.127266191291089153'));
      expect(tx.rrAmount, d('0.127266191291089153'));
      expect(tx.balance, d('0'));
    });

    test('validates identifiers and root hierarchy on a new model', () {
      expect(model().tid, 'model-valid');
      expect(() => model(tid: ''), throwsA(ruleError(AppErrorCode.txBasicInvalidTid)));
      expect(() => model(tid: '0'), throwsA(ruleError(AppErrorCode.txBasicInvalidTid)));
      expect(() => model(rid: ''), throwsA(ruleError(AppErrorCode.txBasicInvalidRid)));
      expect(() => model(pid: ''), throwsA(ruleError(AppErrorCode.txBasicInvalidPid)));
      expect(() => model(rid: 'root'), throwsA(ruleError(AppErrorCode.txBasicInvalidRootRelation)));
    });

    test('validates amounts, account IDs, status, and timestamp', () {
      expect(() => model(srAmount: '0'), throwsA(ruleError(AppErrorCode.txBasicInvalidSrAmount)));
      expect(() => model(rrAmount: '0'), throwsA(ruleError(AppErrorCode.txBasicInvalidRrAmount)));
      expect(() => model(balance: '-1'), throwsA(ruleError(AppErrorCode.txBasicInvalidBalance)));
      expect(() => model(srId: 0), throwsA(ruleError(AppErrorCode.txBasicInvalidSrId)));
      expect(() => model(rrId: 0), throwsA(ruleError(AppErrorCode.txBasicInvalidRrId)));
      expect(() => model(srId: 1, rrId: 1, rid: 'root', pid: 'parent'), throwsA(ruleError(AppErrorCode.txBasicSrIdEqualsRrId)));
      expect(() => model(status: TransactionStatus.values.length), throwsA(ruleError(AppErrorCode.txBasicInvalidStatus)));
      expect(() => model(timestamp: 0), throwsA(ruleError(AppErrorCode.txBasicInvalidTimestamp)));
      expect(
        () => model(timestamp: DateTime.now().toUtc().microsecondsSinceEpoch + 100000),
        throwsA(ruleError(AppErrorCode.txBasicTimestampInFuture)),
      );
    });
  });

  group('create', () {
    test('requires an active root with its full result balance', () async {
      final valid = tree.root.copyWith(status: TransactionStatus.active.index, balance: tree.root.rrAmount);

      expect(repository.canAdd(valid), isTrue);
      expect(
        () => repository.canAdd(valid.copyWith(tid: 'mismatched-root', balance: d('90'))),
        throwsA(ruleError(AppErrorCode.txAddRootBalanceMismatch)),
      );
      expect(
        () => repository.canAdd(valid.copyWith(tid: 'inactive-root', status: TransactionStatus.inactive.index)),
        throwsA(ruleError(AppErrorCode.txAddStatusNotActive)),
      );

      report.add(measure('canAdd', () => repository.canAdd(valid)));
    });

    test('checks child account flow and available parent balance', () async {
      await context.seed(tree.transactions);
      final parent = tree.leaf;

      final validChild = transaction(
        tid: 'valid-child',
        pid: parent.tid,
        rid: tree.root.tid,
        srAmount: '50',
        srId: parent.rrId,
        rrAmount: '60',
        rrId: 3,
        closable: false,
      );
      expect(repository.canAdd(validChild), isTrue);

      expect(
        () => repository.canAdd(validChild.copyWith(tid: 'wrong-account', srId: 4)),
        throwsA(ruleError(AppErrorCode.txAddLeafSrIdMismatch)),
      );

      expect(
        () => repository.canAdd(validChild.copyWith(tid: 'overdrawn-child', srAmount: d('642'))),
        throwsA(ruleError(AppErrorCode.txAddLeafAmountExceedsBalance)),
      );
    });

    test('rejects a closable flag without an ancestor return target', () async {
      await context.seed(tree.transactions);
      final parent = tree.leaf;

      final child = transaction(
        tid: 'closable-child',
        pid: parent.tid,
        rid: tree.root.tid,
        srAmount: '10',
        srId: parent.rrId,
        rrAmount: '12',
        rrId: 3,
        closable: false,
      );
      expect(repository.canAdd(child), isTrue);
      expect(() => repository.canAdd(child.copyWith(closable: true)), throwsA(ruleError(AppErrorCode.txAddLeafClosableNoTarget)));
    });
  });

  group('trade, close, and refund', () {
    test('accepts eligible active leaves from the shared complex tree', () async {
      await context.seed(tree.transactions);

      expect(repository.canTrade(tree.leaf), isTrue);
      expect(repository.canClose(tree.leaf), isTrue);
      expect(repository.canRefund(tree.leaf), isTrue);

      expect(
        () => repository.canClose(tree.tx3.copyWith(status: TransactionStatus.active.index)),
        throwsA(ruleError(AppErrorCode.txCloseNoTarget)),
      );
      expect(() => repository.canTrade(tree.tx1), throwsA(ruleError(AppErrorCode.txTradeInvalidState)));
      expect(() => repository.canRefund(tree.tx1), throwsA(ruleError(AppErrorCode.txRefundInactive)));

      report.add(measure('canTrade', () => repository.canTrade(tree.leaf)));
      report.add(measure('canClose', () => repository.canClose(tree.leaf)));
      report.add(measure('canRefund', () => repository.canRefund(tree.leaf)));
    });

    test('requires a stored trade target with a positive balance', () async {
      final empty = tree.leaf.copyWith(balance: d('0'));
      await context.seed([
        for (final tx in tree.transactions)
          if (tx.tid == tree.leaf.tid) empty else tx,
      ]);

      expect(() => repository.canTrade(empty.copyWith(tid: 'missing')), throwsA(ruleError(AppErrorCode.txTradeNotFound)));
      expect(() => repository.canTrade(empty), throwsA(ruleError(AppErrorCode.txTradeInvalidBalance)));
    });
  });

  group('update, finalize, and delete', () {
    test('protects transactions with descendants and rejects live finalization', () async {
      await context.seed(tree.transactions);

      expect(() => repository.canUpdate(tree.tx3.copyWith(rrAmount: d('131'))), throwsA(ruleError(AppErrorCode.txUpdateCannotChangeSrRr)));
      expect(
        () => repository.canUpdate(tree.leaf.copyWith(status: TransactionStatus.inactive.index, balance: d('0'))),
        throwsA(ruleError(AppErrorCode.txUpdateInactiveRequiresChildren)),
      );
      expect(repository.canFinalize(tree.leaf), isTrue);
      expect(() => repository.canFinalize(tree.root), throwsA(ruleError(AppErrorCode.txUpdateFinalizableRequiresInactiveLeaves)));
      expect(() => repository.canDelete(tree.root), throwsA(ruleError(AppErrorCode.txDeleteActiveChildren)));

      report.add(measure('canTrade', () => repository.canUpdate(tree.leaf)));
    });

    test('allows finalizing and deleting only after descendant states resolve', () async {
      final resolved = [
        for (final tx in tree.transactions)
          if (tx.isRoot)
            tx
          else
            tx.copyWith(
              balance: d('0'),
              status: tx.tid == tree.leaf.tid ? TransactionStatus.closed.index : TransactionStatus.inactive.index,
            ),
      ];
      await context.seed(resolved);

      expect(repository.canFinalize(tree.root), isTrue);
      expect(repository.canDelete(tree.root), isTrue);

      report.add(measure('canFinalize', () => repository.canFinalize(tree.root)));
      report.add(measure('canDelete', () => repository.canDelete(tree.root)));
    });
  });

  test('creating and editing a child preserves precise parent balances', () async {
    final child = transaction(
      tid: 'basic-child',
      pid: tree.leaf.tid,
      rid: tree.root.tid,
      srAmount: '1.000000000000000001',
      srId: tree.leaf.rrId,
      rrAmount: '1.000000000000000001',
      rrId: 3,
      closable: false,
    );

    await context.repository.add(child);

    final storedChild = context.hiveBox.get(child.tid)!;
    expect(storedChild.srAmount, d('1.000000000000000001'));
    expect(context.hiveBox.get(tree.leaf.tid)!.balance, d('640.069799999999999999'));

    await context.repository.update(
      storedChild.copyWith(srAmount: d('0.000000000000000001'), rrAmount: d('0.000000000000000001'), balance: d('0.000000000000000001')),
    );

    expect(context.hiveBox.get(tree.leaf.tid)!.balance, d('641.069799999999999999'));
    expect(context.hiveBox.get(child.tid)!.srAmount, d('0.000000000000000001'));
  });

  test('addAll skips a child that exceeds the updated parent balance', () async {
    TransactionsModel child(String id, String amount, {required bool closable}) => transaction(
      tid: id,
      pid: tree.leaf.tid,
      rid: tree.root.tid,
      srAmount: amount,
      srId: tree.leaf.rrId,
      rrAmount: amount,
      rrId: 3,
      closable: closable,
    );

    final accepted = child('batch-accepted', '100', closable: true);
    final overdrawn = child('batch-overdrawn', '600', closable: false);

    expect(await context.repository.addAll([accepted, overdrawn]), [accepted.tid]);
    expect(context.hiveBox.get(overdrawn.tid), isNull);
    expect(context.hiveBox.get(tree.leaf.tid)!.balance, d('541.0698'));

    report.add(measure('addAll', () async => await context.repository.addAll([accepted, overdrawn])));
  });

  test('batch allocations consume exact normalized thirds without dust', () async {
    final parent = tree.leaf.copyWith(srAmount: d('1'), rrAmount: d('1'), balance: d('1'), status: TransactionStatus.active.index);
    await context.seed([
      for (final tx in tree.transactions)
        if (tx.tid == tree.leaf.tid) parent else tx,
    ]);

    final allocations = const TransactionCalculation().spreadAmount(d('1'), [
      parent,
      parent.copyWith(tid: 'batch-third-row-2'),
      parent.copyWith(tid: 'batch-third-row-3'),
    ]);

    expect(allocations.values.fold<CoreDecimal>(CoreDecimal.zero, (sum, amount) => sum + amount), d('1'));

    final sourceAmounts = [d('0.333333333333333333'), d('0.333333333333333333'), d('0.333333333333333334')];

    final ops = TransactionsBatchOps();
    for (var i = 0; i < sourceAmounts.length; i++) {
      ops.add(
        transaction(
          tid: 'batch-third-child-$i',
          pid: parent.tid,
          rid: tree.root.tid,
          srAmount: sourceAmounts[i].toString(),
          srId: parent.rrId,
          rrAmount: sourceAmounts[i].toString(),
          rrId: 3,
          balance: sourceAmounts[i].toString(),
          closable: false,
        ),
        tag: parent,
      );
    }

    await context.controller.batchOperation(ops);

    expect(ops.isAllSuccess, isTrue, reason: ops.failedMessages.join('\n'));
    expect(context.hiveBox.get(parent.tid)!.balance, d('0'));
    expect(
      [for (var i = 0; i < sourceAmounts.length; i++) context.hiveBox.get('batch-third-child-$i')!.srAmount]
          .fold<CoreDecimal>(CoreDecimal.zero, (sum, amount) => sum + amount),
      d('1'),
    );
  });

  test('closing the canonical leaf returns its balance to the close target', () async {
    await context.repository.close(tree.leaf);
    expect(context.hiveBox.get(tree.leaf.tid)!.closable, false);
    expect(context.hiveBox.get(tree.leaf.tid)!.statusEnum, TransactionStatus.closed);
    expect(context.hiveBox.get(tree.leaf.tid)!.balance, d('0'));
    expect(context.hiveBox.get(tree.root.tid)!.balance, d('8641.0698'));
  });

  test('refunding the canonical leaf restores its parent and removes the leaf', () async {
    await context.repository.refund(tree.leaf);
    expect(context.hiveBox.get(tree.leaf.tid), isNull);

    final tx = context.hiveBox.get(tree.tx7.tid)!;

    expect(tx.balance, d('472.5953'));
    expect(tx.closable, isClosable(tx, context));
  });

  test('finalizing an eligible canonical leaf preserves its balance', () async {
    await context.repository.finalize(tree.leaf);
    final finalized = context.hiveBox.get(tree.leaf.tid)!;

    expect(finalized.closable, false);
    expect(finalized.statusEnum, TransactionStatus.finalized);
    expect(finalized.balance, d('641.0698'));
  });

  test('update clears stale closable flag when parent becomes inactive', () async {
    await context.seed(tree.transactions);
    final child = transaction(
      tid: 'drain-child',
      pid: tree.leaf.tid,
      rid: tree.root.tid,
      srAmount: '600',
      srId: tree.leaf.rrId,
      rrAmount: '600',
      rrId: 3,
      closable: true,
    );
    await context.repository.add(child);
    final storedChild = context.hiveBox.get(child.tid)!;

    await context.repository.update(storedChild.copyWith(srAmount: d('641.0698'), rrAmount: d('641.0698'), balance: d('641.0698')));

    final updatedParent = context.hiveBox.get(child.pid)!;
    expect(updatedParent.balance, d('0'));
    expect(updatedParent.status, TransactionStatus.inactive.index);
    expect(updatedParent.closable, isClosable(updatedParent, context));
  });

  test('batch trades clear stale closable flag on drained inactive parents', () async {
    await context.seed(tree.transactions);

    final batch1 = transaction(
      tid: 'batch-1',
      pid: tree.leaf.tid,
      rid: tree.root.tid,
      srAmount: '641.0698',
      srId: tree.leaf.rrId,
      rrAmount: '900',
      rrId: 2,
      closable: true,
    );

    final batch2 = transaction(
      tid: 'batch-2',
      pid: batch1.tid,
      rid: tree.root.tid,
      srAmount: '900',
      srId: 2,
      rrAmount: '1200',
      rrId: 1,
      closable: true,
    );

    final addedIds = await context.repository.addAll([batch1, batch2]);
    expect(addedIds, ['batch-1', 'batch-2']);

    final storedTx8 = context.hiveBox.get(tree.leaf.tid)!;
    final storedBatch1 = context.hiveBox.get(batch1.tid)!;
    final storedBatch2 = context.hiveBox.get(batch2.tid)!;

    expect(storedTx8.status, TransactionStatus.inactive.index);
    expect(storedTx8.closable, isFalse);

    expect(storedBatch1.status, TransactionStatus.inactive.index);
    expect(storedBatch1.closable, isFalse);

    expect(storedBatch2.status, TransactionStatus.active.index);
    expect(storedBatch2.closable, isClosable(storedBatch2, context));
  });

  test('close marks leaf closed with closable false and credits partial target root', () async {
    await context.seed(tree.transactions);

    await context.repository.close(tree.leaf);

    final closedTx8 = context.hiveBox.get(tree.leaf.tid)!;
    final targetRoot = context.hiveBox.get(tree.root.tid)!;

    expect(closedTx8.status, TransactionStatus.closed.index);
    expect(closedTx8.balance, d('0'));
    expect(closedTx8.closable, isFalse);

    expect(targetRoot.status, TransactionStatus.partial.index);
    expect(targetRoot.balance, d('8641.0698'));
  });

  test('close marks leaf closed with closable false and reactivates target parent when branch completes', () async {
    await context.seed(tree.transactions);

    final tx9 = tree.transactions.firstWhere((tx) => tx.tid.endsWith('tx9'));

    final c1 = transaction(
      tid: 'tx9-c1',
      pid: tx9.tid,
      rid: tx9.tid,
      srAmount: tx9.balance.toString(),
      srId: tx9.rrId,
      rrAmount: '2200',
      rrId: tx9.srId,
      closable: false,
    );
    await context.repository.add(c1);

    final gc1 = transaction(
      tid: 'tx9-gc1',
      pid: c1.tid,
      rid: tx9.tid,
      srAmount: '2200',
      srId: c1.rrId,
      rrAmount: '0.15',
      rrId: tx9.rrId,
      closable: true,
    );
    await context.repository.add(gc1);

    await context.repository.close(gc1);

    final closedGc1 = context.hiveBox.get(gc1.tid)!;
    final reactivatedTx9 = context.hiveBox.get(tx9.tid)!;

    expect(closedGc1.status, TransactionStatus.closed.index);
    expect(closedGc1.balance, d('0'));
    expect(closedGc1.closable, isFalse);

    expect(reactivatedTx9.status, TransactionStatus.active.index);
    expect(reactivatedTx9.balance, d('0.15'));
  });

  test('close marks leaf closed with closable false and credits target parent', () async {
    await context.seed(tree.transactions);
    await context.repository.close(tree.leaf);

    final closedTx8 = context.hiveBox.get(tree.leaf.tid)!;
    final targetRoot = context.hiveBox.get(tree.root.tid)!;

    expect(closedTx8.status, TransactionStatus.closed.index);
    expect(closedTx8.balance, d('0'));
    expect(closedTx8.closable, isFalse);

    expect(targetRoot.status, TransactionStatus.partial.index);
    expect(targetRoot.balance, d('8641.0698'));
  });

  test('close reactivates target parent to active when all branch leaves are closed', () async {
    await context.seed(tree.transactions);

    final tx9 = tree.transactions.firstWhere((tx) => tx.tid.endsWith('tx9'));

    final c1 = transaction(
      tid: 'tx9-c1',
      pid: tx9.tid,
      rid: tx9.tid,
      srAmount: tx9.balance.toString(),
      srId: tx9.rrId,
      rrAmount: '2200',
      rrId: tx9.srId,
      closable: false,
    );
    await context.repository.add(c1);

    final gc1 = transaction(
      tid: 'tx9-gc1',
      pid: c1.tid,
      rid: tx9.tid,
      srAmount: '2200',
      srId: c1.rrId,
      rrAmount: '0.15',
      rrId: tx9.rrId,
      closable: true,
    );

    await context.repository.add(gc1);
    await context.repository.close(gc1);

    final closedGc1 = context.hiveBox.get(gc1.tid)!;
    final reactivatedTx9 = context.hiveBox.get(tx9.tid)!;

    expect(closedGc1.status, TransactionStatus.closed.index);
    expect(closedGc1.balance, d('0'));
    expect(closedGc1.closable, isFalse);

    expect(reactivatedTx9.status, TransactionStatus.active.index);
    expect(reactivatedTx9.balance, d('0.15'));
  });
}
