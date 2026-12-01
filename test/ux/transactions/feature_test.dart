import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/controller.dart';
import 'package:jxledger/features/transactions/mixins/flags.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/page.dart';
import 'package:jxledger/features/transactions/screens/active.dart';
import 'package:jxledger/features/transactions/screens/finalized.dart';
import 'package:jxledger/features/transactions/screens/history.dart';
import 'package:jxledger/features/transactions/screens/journal.dart';
import 'package:jxledger/features/transactions/screens/overview.dart';
import 'package:jxledger/features/transactions/widgets/panel_item.dart';
import 'package:jxledger/features/transactions/widgets/status_text.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../units/transactions/support.dart';

class _TestCryptosController extends ChangeNotifier
    implements CryptosController {
  @override
  final bool hasCryptos;

  _TestCryptosController({this.hasCryptos = true});

  @override
  bool isEmpty() => !hasCryptos;

  @override
  bool isNotEmpty() => hasCryptos;

  @override
  String? getSymbol(int id) => 'Coin $id';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestRatesController extends ChangeNotifier implements RatesController {
  @override
  void updateNeedRates() {}

  @override
  void addQueue(int sourceId, int targetId, {bool force = true}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestStateController implements StateController {
  final values = <String, dynamic>{};

  @override
  dynamic get(String key, {dynamic defaultValue}) =>
      values[key] ?? defaultValue;

  @override
  void set(String key, dynamic value) => values[key] = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FlagsHarness with TransactionsMixinsFlags {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final locator = GetIt.instance;
  late TransactionsTestContext context;
  late TransactionsTreeFixture tree;

  setUp(() async {
    await locator.reset();
    tree = TransactionsTreeFixture.complex();
    locator.registerSingleton<CryptosController>(_TestCryptosController());
    locator.registerSingleton<RatesController>(_TestRatesController());
    locator.registerSingleton<StateController>(_TestStateController());
    context = await TransactionsTestContext.open(
      'transactions_feature_widgets_test',
    );
    locator.registerSingleton<TransactionsController>(context.controller);
  });

  tearDown(() async {
    await context.close();
    await locator.reset();
  });

  testWidgets('StatusText renders every transaction status', (tester) async {
    for (final status in TransactionStatus.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TransactionsWidgetsStatusText(status)),
        ),
      );
      expect(
        find.text(status.name[0].toUpperCase() + status.name.substring(1)),
        findsOneWidget,
      );
    }
  });

  testWidgets('PanelItem renders title and balance subtitle', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TransactionsWidgetsPanelItem(
            title: 'Profit',
            subtitle: '12.50 USD',
            value: 12.5,
          ),
        ),
      ),
    );
    expect(find.text('Profit'), findsOneWidget);
    expect(find.text('+12.50 USD'), findsOneWidget);
  });

  test('page view modes include all transaction screens', () {
    expect(TransactionsViewMode.values.map((mode) => mode.name), [
      'overview',
      'active',
      'journal',
      'history',
      'finalized',
    ]);
  });

  testWidgets('transactions page prompts for crypto data when unavailable', (
    tester,
  ) async {
    await locator.unregister<CryptosController>();
    locator.registerSingleton<CryptosController>(
      _TestCryptosController(hasCryptos: false),
    );

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: TransactionsPage())),
    );
    await tester.pump();

    expect(find.text('Cryptocurrency data not available'), findsOneWidget);
    expect(
      find.text(
        'You need to fetch the latest crypto list before adding transactions.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('transactions page shows its empty-database action screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: TransactionsPage())),
    );
    await tester.pump();

    expect(find.text('Add Transaction'), findsOneWidget);
    expect(find.text('Add New'), findsOneWidget);
  });

  testWidgets('transaction screens render empty states', (tester) async {
    final commonFlags = <String, Map<TransactionsFlagsType, bool>>{};
    final screens = <Widget>[
      TransactionsActiveView(
        transactions: const [],
        txsFlags: commonFlags,
        filterMode: 0,
        sortMode: 0,
        onStatusChanged: () {},
        panelsAction: '',
      ),
      TransactionsOverviewView(
        transactions: const [],
        txsFlags: commonFlags,
        filterMode: 0,
        sortMode: 0,
        onStatusChanged: () {},
        panelsAction: '',
      ),
      TransactionsJournalView(
        transactions: const [],
        txsFlags: commonFlags,
        filterMode: 0,
        onStatusChanged: () {},
      ),
      TransactionHistory(
        transactions: const [],
        sortMode: 0,
        onStatusChanged: () {},
        panelsAction: '',
        txsFlags: commonFlags,
      ),
      TransactionsFinalizedView(
        transactions: const [],
        txsFlags: commonFlags,
        filterMode: 0,
        onStatusChanged: () {},
        panelsAction: '',
      ),
    ];

    const emptyMessages = [
      'No active transactions available',
      'No active transactions available',
      'No transactions available',
      null,
      'No finalized transactions available',
    ];

    for (var index = 0; index < screens.length; index++) {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: screens[index])),
      );
      await tester.pump();
      final message = emptyMessages[index];
      if (message != null) {
        expect(find.text(message), findsOneWidget);
      }
    }
    await tester.pump(const Duration(milliseconds: 100));
  });

  test('flags mixin reads precomputed flags for a canonical transaction', () {
    final flags = _FlagsHarness()
      ..fxs = {
        tree.leaf.tid: {
          TransactionsFlagsType.tradable: true,
          TransactionsFlagsType.closable: false,
          TransactionsFlagsType.hasLeaf: true,
        },
      };

    expect(flags.fxsIsTradable(tree.leaf), isTrue);
    expect(flags.fxsIsClosable(tree.leaf), isFalse);
    expect(flags.fxsHasLeaf(tree.leaf), isTrue);
  });
}
