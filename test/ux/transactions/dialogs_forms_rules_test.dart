import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:jxledger/app/router.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/controller.dart';
import 'package:jxledger/features/transactions/dialogs/batch_action.dart';
import 'package:jxledger/features/transactions/dialogs/batch_edit.dart';
import 'package:jxledger/features/transactions/dialogs/details.dart';
import 'package:jxledger/features/transactions/forms/create.dart';
import 'package:jxledger/features/transactions/forms/edit.dart';
import 'package:jxledger/features/transactions/forms/trade.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/repository.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../faker/controllers.dart';
import '../../faker/runtime.dart';
import '../../support/ux.dart';
import '../../units/transactions/support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final locator = GetIt.instance;
  late TestRuntime runtime;
  late TransactionsTreeFixture tree;
  late TransactionsRepository transactionRepository;
  late TransactionsController transactions;

  setUp(() async {
    runtime = await bootTestRuntime();
    tree = TransactionsTreeFixture.complex();
    locator.registerSingleton<CryptosController>(CryptosControllerFaker());
    locator.registerSingleton<RatesController>(
      RatesControllerFaker(defaultRate: Decimal.one),
    );
    transactionRepository = TransactionsRepository()
      ..boxNameDefault = 'transactions_dialogs_forms_test'
      ..box = runtime.box<TransactionsModel>('transactions_dialogs_forms_test');
    transactions = TransactionsController(transactionRepository);
    locator.registerSingleton<TransactionsController>(transactions);
    locator.registerSingleton<StateController>(StateControllerFaker());
    await transactionRepository.box.replace(tree.transactions);
    transactionRepository.resetIndexes();
    transactions.start();
  });

  tearDown(() async {
    transactions.dispose();
    await runtime.dispose();
    await locator.reset();
  });

  Future<void> pumpDialog(WidgetTester tester, Widget child) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        home: Scaffold(body: child),
      ),
    );
    await settleWidgets(tester);
  }

  Future<void> chooseCoin(
    WidgetTester tester,
    String coin, {
    int index = 0,
  }) async {
    await selectUxCrypto(tester, coin, coin == 'BTC' ? 1 : 2, index: index);
  }

  Future<void> enterAmount(
    WidgetTester tester,
    String value, {
    int index = 0,
  }) async {
    await tester.enterText(uxTextField(tester, 'Amount', index: index), value);
    await tester.pump(const Duration(milliseconds: 150));
  }

  testWidgets(
    'Create form saves a normal transaction and validates source/target coin selection',
    (tester) async {
      await pumpDialog(tester, TransactionFormCreate(onSave: (_, _) {}));

      await enterAmount(tester, '100');
      await chooseCoin(tester, 'BTC');
      await enterAmount(tester, '125', index: 1);
      await chooseCoin(tester, 'USD', index: 1);
      await tester.tap(find.text('Create New'));
      await settleWidgets(tester);

      await waitForAsyncCondition(
        tester,
        () =>
            transactionRepository.extract().length ==
            tree.transactions.length + 1,
        reason: 'Create form did not persist its new transaction.',
      );
      final stored = transactionRepository.extract();
      final created = stored.singleWhere(
        (tx) => !tree.byId.containsKey(tx.tid),
      );
      expect(stored, hasLength(tree.transactions.length + 1));
      expect(created.srAmount, d('100'));
      expect(created.rrAmount, d('125'));
      expect(created.srId, 1);
      expect(created.rrId, 2);
    },
    timeout: widgetTestTimeout,
  );

  testWidgets(
    'Create form converts a transaction to capital when selected',
    (tester) async {
      await pumpDialog(tester, TransactionFormCreate(onSave: (_, _) {}));

      await enterAmount(tester, '75');
      await chooseCoin(tester, 'BTC');
      await tester.tap(find.byType(Checkbox));
      await settleWidgets(tester);
      await tester.tap(find.text('Create New'));
      await settleWidgets(tester);

      await waitForAsyncCondition(
        tester,
        () =>
            transactionRepository.extract().length ==
            tree.transactions.length + 1,
        reason: 'Capital creation did not persist its new transaction.',
      );
      final stored = transactionRepository.extract();
      final created = stored.singleWhere(
        (tx) => !tree.byId.containsKey(tx.tid),
      );
      expect(stored, hasLength(tree.transactions.length + 1));
      expect(created.isCapital, isTrue);
      expect(created.rrAmount, d('75'));
      expect(created.srId, 1);
    },
    timeout: widgetTestTimeout,
  );

  testWidgets(
    'Trade form saves a child transaction with the selected target coin',
    (tester) async {
      await pumpDialog(
        tester,
        TransactionFormTrade(initialData: tree.leaf, onSave: (_, _) {}),
      );

      await enterAmount(tester, '25');
      await enterAmount(tester, '30', index: 1);
      await chooseCoin(tester, 'USD');
      await tester.tap(find.text('Trade'));
      await settleWidgets(tester);

      await waitForAsyncCondition(
        tester,
        () => transactionRepository.extract().any(
          (tx) => tx.pid == tree.leaf.tid && !tree.byId.containsKey(tx.tid),
        ),
        reason: 'Trade form did not persist its new child transaction.',
      );
      final child = transactionRepository.extract().singleWhere(
        (tx) => tx.pid == tree.leaf.tid && !tree.byId.containsKey(tx.tid),
      );
      expect(child.pid, tree.leaf.tid);
      expect(child.srAmount, d('25'));
      expect(child.rrAmount, d('30'));
    },
    timeout: widgetTestTimeout,
  );

  testWidgets(
    'Edit form exposes initial values and updates a canonical transaction',
    (tester) async {
      final tx = tree.leaf;
      await pumpDialog(
        tester,
        TransactionFormEdit(initialData: tx, onSave: (_, _) {}),
      );

      expect(find.text('Edit Transaction'), findsOneWidget);
      expect(find.text(tree.leaf.srAmount.toString()), findsWidgets);
      await enterAmount(tester, '110');
      await tester.tap(find.text('Update'));
      await settleWidgets(tester);

      await waitForAsyncCondition(
        tester,
        () => transactionRepository.get(tx.tid)?.srAmount == d('110'),
        reason: 'Edit form did not persist the updated transaction.',
      );
      expect(transactionRepository.get(tx.tid)!.srAmount, d('110'));
    },
    timeout: widgetTestTimeout,
  );

  testWidgets(
    'Empty batch edit and batch action dialogs show their empty states',
    (tester) async {
      await pumpDialog(
        tester,
        TransactionsDialogsBatchEdit(transactions: const [], onSave: (_) {}),
      );
      expect(find.text('No transactions to edit'), findsOneWidget);

      await pumpDialog(
        tester,
        TransactionsDialogsBatchAction(
          transactions: const [],
          mode: TransactionsBatchActionMode.close,
          onSave: (_) {},
        ),
      );
      expect(find.text('No transactions to close'), findsOneWidget);
    },
    timeout: widgetTestTimeout,
  );

  testWidgets(
    'Transaction details renders canonical information and close action',
    (tester) async {
      await pumpDialog(tester, TransactionsDialogsDetails(tx: tree.leaf));

      expect(find.text('Transaction Information'), findsOneWidget);
      expect(find.text('No notes available'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
    },
    timeout: widgetTestTimeout,
  );
}
