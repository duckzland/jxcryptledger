import 'package:jxledger/app/layout.dart';
import 'package:jxledger/core/locator.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/controller.dart';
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
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../faker/controllers.dart';
import '../../support/ux.dart';
import '../../units/transactions/support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final locator = CoreLocator.get;
  late TransactionsTestContext context;
  late TransactionsTreeFixture tree;

  setUp(() async {
    locator.reset();
    tree = TransactionsTreeFixture.complex();
    locator.registerSingleton<CryptosController>(CryptosControllerFaker());
    locator.registerSingleton<RatesController>(RatesControllerFaker());
    locator.registerSingleton<StateController>(StateControllerFaker());
    context = await TransactionsTestContext.open('transactions_feature_widgets_test');
    locator.registerSingleton<TransactionsController>(context.controller);

    AppLayout.setActions = (_) {};
    AppLayout.setTitle = (_) {};
  });

  tearDown(() async {
    AppLayout.setActions = null;
    AppLayout.setTitle = null;
    await context.close();
    locator.reset();
  });

  Future<void> pumpPage(WidgetTester tester, {required Widget child, String title = 'Transactions'}) =>
      pumpApp(tester, title: title, child: child);

  testWidgets('StatusText renders every transaction status', (tester) async {
    for (final status in TransactionStatus.values) {
      await pumpPage(tester, child: TransactionsWidgetsStatusText(status));
      expect(find.text(status.name[0].toUpperCase() + status.name.substring(1)), findsOneWidget);
    }
  }, timeout: widgetTestTimeout);

  testWidgets('PanelItem renders title and balance subtitle', (tester) async {
    await pumpPage(
      tester,
      child: const TransactionsWidgetsPanelItem(title: 'Profit', subtitle: '12.50 USD', value: 12.5),
    );
    expect(find.text('Profit'), findsOneWidget);
    expect(find.text('+12.50 USD'), findsOneWidget);
  }, timeout: widgetTestTimeout);

  test('page view modes include all transaction screens', () {
    expect(TransactionsViewMode.values.map((mode) => mode.name), ['overview', 'active', 'journal', 'history', 'finalized']);
  });

  testWidgets('transactions page prompts for crypto data when unavailable', (tester) async {
    locator.unregister<CryptosController>();
    locator.registerSingleton<CryptosController>(CryptosControllerFaker.empty());

    await pumpPage(tester, child: const TransactionsPage());

    expect(find.text('Cryptocurrency data not available'), findsOneWidget);
    expect(find.text('You need to fetch the latest crypto list before adding transactions.'), findsOneWidget);
  }, timeout: widgetTestTimeout);

  testWidgets('transactions page shows its empty-database action screen', (tester) async {
    await pumpPage(tester, child: const TransactionsPage());

    expect(find.text('Add Transaction'), findsOneWidget);
    expect(find.text('Add New'), findsOneWidget);
  }, timeout: widgetTestTimeout);

  testWidgets('transaction screens render empty states', (tester) async {
    final screens = <Widget>[
      TransactionsActiveView(transactions: const [], filterMode: 0, sortMode: 0, onStatusChanged: () {}),
      TransactionsOverviewView(transactions: const [], filterMode: 0, sortMode: 0, onStatusChanged: () {}),
      TransactionsJournalView(transactions: const [], filterMode: 0, onStatusChanged: () {}),
      TransactionHistory(transactions: const [], sortMode: 0, onStatusChanged: () {}),
      TransactionsFinalizedView(transactions: const [], filterMode: 0, onStatusChanged: () {}),
    ];

    const emptyMessages = [
      'No active transactions available',
      'No active transactions available',
      'No transactions available',
      null,
      'No finalized transactions available',
    ];

    for (var index = 0; index < screens.length; index++) {
      await pumpPage(tester, child: screens[index]);
      final message = emptyMessages[index];
      if (message != null) {
        expect(find.text(message), findsOneWidget);
      }
    }
  }, timeout: widgetTestTimeout);

  test('controller computes and caches capabilities for a canonical transaction', () async {
    final ctx = await TransactionsTestContext.open('capabilities_test');
    addTearDown(ctx.close);
    await ctx.seed(tree.transactions);

    final controller = ctx.controller;

    expect(controller.isTradable(tree.leaf), isTrue);
    expect(controller.isClosable(tree.leaf), isTrue);
    expect(controller.hasLeaf(tree.leaf), isFalse);

    expect(controller.isTradable(tree.leaf), isTrue);
    expect(controller.isClosable(tree.leaf), isTrue);
    expect(controller.hasLeaf(tree.leaf), isFalse);
  });
}
