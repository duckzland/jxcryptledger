import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:decimal/decimal.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/batch/ops.dart';
import 'package:jxledger/features/transactions/calculations.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/repository.dart';

import '../../faker/controllers.dart';
import 'support.dart';

void main() {
  final locator = GetIt.instance;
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
      timestamp:
          timestamp ?? DateTime.now().toUtc().microsecondsSinceEpoch - 1000,
      meta: const {},
    );

    test('normalizes crypto amounts to 18 decimal places', () {
      final tx = model(
        tid: 'precision-limited',
        srAmount:
            '0.127266191291089153004429207673135602572699339075740039250169142912',
        rrAmount:
            '0.127266191291089153004429207673135602572699339075740039250169142912',
        balance:
            '0.000000000000000000004429207673135602572699339075740039250169142912',
      );

      expect(tx.srAmount, d('0.127266191291089153'));
      expect(tx.rrAmount, d('0.127266191291089153'));
      expect(tx.balance, d('0'));
    });

    test('validates identifiers and root hierarchy on a new model', () {
      expect(model().tid, 'model-valid');
      expect(
        () => model(tid: ''),
        throwsA(ruleError(AppErrorCode.txBasicInvalidTid)),
      );
      expect(
        () => model(tid: '0'),
        throwsA(ruleError(AppErrorCode.txBasicInvalidTid)),
      );
      expect(
        () => model(rid: ''),
        throwsA(ruleError(AppErrorCode.txBasicInvalidRid)),
      );
      expect(
        () => model(pid: ''),
        throwsA(ruleError(AppErrorCode.txBasicInvalidPid)),
      );
      expect(
        () => model(rid: 'root'),
        throwsA(ruleError(AppErrorCode.txBasicInvalidRootRelation)),
      );
    });

    test('validates amounts, account IDs, status, and timestamp', () {
      expect(
        () => model(srAmount: '0'),
        throwsA(ruleError(AppErrorCode.txBasicInvalidSrAmount)),
      );
      expect(
        () => model(rrAmount: '0'),
        throwsA(ruleError(AppErrorCode.txBasicInvalidRrAmount)),
      );
      expect(
        () => model(balance: '-1'),
        throwsA(ruleError(AppErrorCode.txBasicInvalidBalance)),
      );
      expect(
        () => model(srId: 0),
        throwsA(ruleError(AppErrorCode.txBasicInvalidSrId)),
      );
      expect(
        () => model(rrId: 0),
        throwsA(ruleError(AppErrorCode.txBasicInvalidRrId)),
      );
      expect(
        () => model(srId: 1, rrId: 1, rid: 'root', pid: 'parent'),
        throwsA(ruleError(AppErrorCode.txBasicSrIdEqualsRrId)),
      );
      expect(
        () => model(status: TransactionStatus.values.length),
        throwsA(ruleError(AppErrorCode.txBasicInvalidStatus)),
      );
      expect(
        () => model(timestamp: 0),
        throwsA(ruleError(AppErrorCode.txBasicInvalidTimestamp)),
      );
      expect(
        () => model(
          timestamp: DateTime.now().toUtc().microsecondsSinceEpoch + 100000,
        ),
        throwsA(ruleError(AppErrorCode.txBasicTimestampInFuture)),
      );
    });
  });

  group('create', () {
    test('requires an active root with its full result balance', () async {
      final valid = tree.root.copyWith(
        status: TransactionStatus.active.index,
        balance: tree.root.rrAmount,
      );

      expect(repository.canAdd(valid), isTrue);
      expect(
        () => repository.canAdd(
          valid.copyWith(tid: 'mismatched-root', balance: d('90')),
        ),
        throwsA(ruleError(AppErrorCode.txAddRootBalanceMismatch)),
      );
      expect(
        () => repository.canAdd(
          valid.copyWith(
            tid: 'inactive-root',
            status: TransactionStatus.inactive.index,
          ),
        ),
        throwsA(ruleError(AppErrorCode.txAddStatusNotActive)),
      );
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
        () => repository.canAdd(
          validChild.copyWith(tid: 'wrong-account', srId: 4),
        ),
        throwsA(ruleError(AppErrorCode.txAddLeafSrIdMismatch)),
      );

      expect(
        () => repository.canAdd(
          validChild.copyWith(tid: 'overdrawn-child', srAmount: d('642')),
        ),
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
      expect(
        () => repository.canAdd(child.copyWith(closable: true)),
        throwsA(ruleError(AppErrorCode.txAddLeafClosableNoTarget)),
      );
    });
  });

  group('trade, close, and refund', () {
    test(
      'accepts eligible active leaves from the shared complex tree',
      () async {
        await context.seed(tree.transactions);

        expect(repository.canTrade(tree.leaf), isTrue);
        expect(repository.canClose(tree.leaf), isTrue);
        expect(repository.canRefund(tree.leaf), isTrue);

        expect(
          () => repository.canClose(
            tree.tx3.copyWith(status: TransactionStatus.active.index),
          ),
          throwsA(ruleError(AppErrorCode.txCloseNoTarget)),
        );
        expect(
          () => repository.canTrade(tree.tx1),
          throwsA(ruleError(AppErrorCode.txTradeInvalidState)),
        );
        expect(
          () => repository.canRefund(tree.tx1),
          throwsA(ruleError(AppErrorCode.txRefundInactive)),
        );
      },
    );

    test('requires a stored trade target with a positive balance', () async {
      final empty = tree.leaf.copyWith(balance: d('0'));
      await context.seed([
        for (final tx in tree.transactions)
          if (tx.tid == tree.leaf.tid) empty else tx,
      ]);

      expect(
        () => repository.canTrade(empty.copyWith(tid: 'missing')),
        throwsA(ruleError(AppErrorCode.txTradeNotFound)),
      );
      expect(
        () => repository.canTrade(empty),
        throwsA(ruleError(AppErrorCode.txTradeInvalidBalance)),
      );
    });
  });

  group('update, finalize, and delete', () {
    test(
      'protects transactions with descendants and rejects live finalization',
      () async {
        await context.seed(tree.transactions);

        expect(
          () => repository.canUpdate(tree.tx3.copyWith(rrAmount: d('131'))),
          throwsA(ruleError(AppErrorCode.txUpdateCannotChangeSrRr)),
        );
        expect(
          () => repository.canUpdate(
            tree.leaf.copyWith(
              status: TransactionStatus.inactive.index,
              balance: d('0'),
            ),
          ),
          throwsA(ruleError(AppErrorCode.txUpdateInactiveRequiresChildren)),
        );
        expect(repository.canFinalize(tree.leaf), isTrue);
        expect(
          () => repository.canFinalize(tree.root),
          throwsA(
            ruleError(AppErrorCode.txUpdateFinalizableRequiresInactiveLeaves),
          ),
        );
        expect(
          () => repository.canDelete(tree.root),
          throwsA(ruleError(AppErrorCode.txDeleteActiveChildren)),
        );
      },
    );

    test(
      'allows finalizing and deleting only after descendant states resolve',
      () async {
        final resolved = [
          for (final tx in tree.transactions)
            if (tx.isRoot)
              tx
            else
              tx.copyWith(
                balance: d('0'),
                status: tx.tid == tree.leaf.tid
                    ? TransactionStatus.closed.index
                    : TransactionStatus.inactive.index,
              ),
        ];
        await context.seed(resolved);

        expect(repository.canFinalize(tree.root), isTrue);
        expect(repository.canDelete(tree.root), isTrue);
      },
    );
  });

  test(
    'creating and editing a child preserves precise parent balances',
    () async {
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
      expect(
        context.hiveBox.get(tree.leaf.tid)!.balance,
        d('640.069799999999999999'),
      );

      await context.repository.update(
        storedChild.copyWith(
          srAmount: d('0.000000000000000001'),
          rrAmount: d('0.000000000000000001'),
          balance: d('0.000000000000000001'),
        ),
      );

      expect(
        context.hiveBox.get(tree.leaf.tid)!.balance,
        d('641.069799999999999999'),
      );
      expect(
        context.hiveBox.get(child.tid)!.srAmount,
        d('0.000000000000000001'),
      );
    },
  );

  test(
    'addAll skips a child that exceeds the updated parent balance',
    () async {
      TransactionsModel child(String id, String amount) => transaction(
        tid: id,
        pid: tree.leaf.tid,
        rid: tree.root.tid,
        srAmount: amount,
        srId: tree.leaf.rrId,
        rrAmount: amount,
        rrId: 3,
        closable: false,
      );

      final accepted = child('batch-accepted', '100');
      final overdrawn = child('batch-overdrawn', '600');

      expect(await context.repository.addAll([accepted, overdrawn]), [
        accepted.tid,
      ]);
      expect(context.hiveBox.get(overdrawn.tid), isNull);
      expect(context.hiveBox.get(tree.leaf.tid)!.balance, d('541.0698'));
    },
  );

  test(
    'batch allocations consume exact normalized thirds without dust',
    () async {
      final parent = tree.leaf.copyWith(
        srAmount: d('1'),
        rrAmount: d('1'),
        balance: d('1'),
        status: TransactionStatus.active.index,
      );
      await context.seed([
        for (final tx in tree.transactions)
          if (tx.tid == tree.leaf.tid) parent else tx,
      ]);

      final allocations = const TransactionCalculation().spreadAmount(d('1'), [
        parent,
        parent.copyWith(tid: 'batch-third-row-2'),
        parent.copyWith(tid: 'batch-third-row-3'),
      ]);

      expect(
        allocations.values.fold<Decimal>(
          Decimal.zero,
          (sum, amount) => sum + amount,
        ),
        d('1'),
      );

      final sourceAmounts = [
        d('0.333333333333333333'),
        d('0.333333333333333333'),
        d('0.333333333333333334'),
      ];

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
        [
          for (var i = 0; i < sourceAmounts.length; i++)
            context.hiveBox.get('batch-third-child-$i')!.srAmount,
        ].fold<Decimal>(Decimal.zero, (sum, amount) => sum + amount),
        d('1'),
      );
    },
  );

  test(
    'closing the canonical leaf returns its balance to the close target',
    () async {
      await context.repository.close(tree.leaf);

      expect(
        context.hiveBox.get(tree.leaf.tid)!.statusEnum,
        TransactionStatus.closed,
      );
      expect(context.hiveBox.get(tree.leaf.tid)!.balance, d('0'));
      expect(context.hiveBox.get(tree.root.tid)!.balance, d('8641.0698'));
    },
  );

  test(
    'refunding the canonical leaf restores its parent and removes the leaf',
    () async {
      await context.repository.refund(tree.leaf);

      expect(context.hiveBox.get(tree.leaf.tid), isNull);
      expect(context.hiveBox.get(tree.tx7.tid)!.balance, d('472.5953'));
    },
  );

  test('finalizing an eligible canonical leaf preserves its balance', () async {
    await context.repository.finalize(tree.leaf);

    final finalized = context.hiveBox.get(tree.leaf.tid)!;
    expect(finalized.statusEnum, TransactionStatus.finalized);
    expect(finalized.balance, d('641.0698'));
  });

  test('profiles create-rule validation against the canonical tree', () async {
    await context.seed(tree.transactions);
    final candidate = transaction(
      tid: 'validation-measure-child',
      pid: tree.leaf.tid,
      rid: tree.root.tid,
      srAmount: '10',
      srId: tree.leaf.rrId,
      rrAmount: '12',
      rrId: 3,
      closable: false,
    );
    final result = measure(
      'canAdd',
      () => repository.canAdd(candidate),
      warmups: 20,
      repetitions: 200,
    );

    expect(repository.canAdd(candidate), isTrue);
    reportPerformance('Transaction validation', [result]);
  });

  test('profiles the canonical leaf trade validation', () {
    final result = measure(
      'canTrade',
      () => context.repository.canTrade(tree.leaf),
      warmups: 20,
      repetitions: 200,
    );

    expect(context.repository.canTrade(tree.leaf), isTrue);
    reportPerformance('Transaction validation', [result]);
  });
}
