import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:jxledger/app/router.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/cryptos/model.dart';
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
  ];

  @override
  String? getSymbol(int id) =>
      cryptos.where((crypto) => crypto.id == id).firstOrNull?.symbol;

  @override
  CryptosModel? get(String id) =>
      cryptos.where((crypto) => crypto.id.toString() == id).firstOrNull;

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
  @override
  void updateNeedRates() {}

  @override
  void addQueue(int sourceId, int targetId, {bool force = true}) {}

  @override
  Decimal getStoredRate(int sourceId, int targetId, {bool throwable = false}) =>
      Decimal.one;

  @override
  Future<void> deleteById(int sourceId, int targetId) async {}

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
  TestWidgetsFlutterBinding.ensureInitialized();

  final locator = GetIt.instance;
  late TestRuntime runtime;
  late TransactionsTreeFixture tree;
  late TransactionsRepository transactionRepository;
  late TransactionsController transactions;

  setUp(() async {
    runtime = await bootTestRuntime();
    tree = TransactionsTreeFixture.complex();
    locator.registerSingleton<CryptosController>(_TestCryptosController());
    locator.registerSingleton<RatesController>(_TestRatesController());
    transactionRepository = TransactionsRepository()
      ..boxNameDefault = 'transactions_dialogs_forms_test'
      ..box = runtime.box<TransactionsModel>('transactions_dialogs_forms_test');
    transactions = TransactionsController(transactionRepository);
    locator.registerSingleton<TransactionsController>(transactions);
    locator.registerSingleton<StateController>(_TestStateController());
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
    final coinDecorators = find.byWidgetPredicate(
      (widget) =>
          widget is InputDecorator && widget.decoration.labelText == 'Coin',
    );
    final field = find
        .ancestor(
          of: coinDecorators.at(index),
          matching: find.byType(TextField),
        )
        .first;
    await tester.tap(field);
    await tester.enterText(field, coin);
    await tester.pump(const Duration(milliseconds: 100));
    await settleWidgets(tester);
    await tester.tap(find.text('$coin (#${coin == 'SRC' ? 1 : 2})'));
    await settleWidgets(tester);
  }

  Future<void> enterAmount(
    WidgetTester tester,
    String value, {
    int index = 0,
  }) async {
    final fields = find.byWidgetPredicate(
      (widget) =>
          widget is InputDecorator && widget.decoration.labelText == 'Amount',
    );
    final field = find
        .ancestor(of: fields.at(index), matching: find.byType(TextField))
        .first;
    await tester.enterText(field, value);
    await tester.pump(const Duration(milliseconds: 150));
  }

  testWidgets(
    'Create form saves a normal transaction and validates source/target coin selection',
    (tester) async {
      await pumpDialog(tester, TransactionFormCreate(onSave: (_, _) {}));

      await enterAmount(tester, '100');
      await chooseCoin(tester, 'SRC');
      await enterAmount(tester, '125', index: 1);
      await chooseCoin(tester, 'RES', index: 1);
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
      await chooseCoin(tester, 'SRC');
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
      await chooseCoin(tester, 'RES');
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
