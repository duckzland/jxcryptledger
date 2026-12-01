import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/app/layout.dart';
import 'package:jxledger/app/router.dart';
import 'package:jxledger/features/archives/controller.dart';
import 'package:jxledger/features/archives/model.dart';
import 'package:jxledger/features/archives/page.dart';
import 'package:jxledger/features/archives/repository.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/controller.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/repository.dart';
import 'package:jxledger/features/watchboard/panels/controller.dart';
import 'package:jxledger/features/watchboard/panels/model.dart';
import 'package:jxledger/features/watchboard/panels/repository.dart';
import 'package:jxledger/features/watchers/controller.dart';
import 'package:jxledger/features/watchers/model.dart';
import 'package:jxledger/features/watchers/repository.dart';
import 'package:jxledger/system/settings/controller.dart';
import 'package:jxledger/system/settings/model.dart';
import 'package:jxledger/system/settings/repository.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../faker/controllers.dart';
import '../../faker/runtime.dart';
import '../../support/units.dart';
import '../../support/ux.dart';

WatchersModel _sourceWatcher() {
  return WatchersModel(
    wid: 'archive-source',
    srId: 1,
    rrId: 2,
    rates: d('2.5'),
    sent: 0,
    operator: 2,
    limit: 3,
    duration: 5,
    message: 'archive fixture',
    timestamp: DateTime.now()
        .toUtc()
        .subtract(const Duration(minutes: 5))
        .microsecondsSinceEpoch,
    meta: const {},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final locator = GetIt.instance;
  late TestRuntime runtime;
  late CryptosControllerFaker cryptos;
  late RatesControllerFaker rates;
  late TransactionsRepository transactionsRepository;
  late TransactionsController transactions;
  late PanelsController panels;
  late WatchersController watchers;
  late SettingsController settings;
  late ArchivesController archives;

  setUp(() async {
    runtime = await bootTestRuntime();
    cryptos = CryptosControllerFaker();
    rates = RatesControllerFaker();
    locator.registerSingleton<CryptosController>(cryptos);
    locator.registerSingleton<RatesController>(rates);
    locator.registerSingleton<StateController>(StateControllerFaker());

    transactionsRepository = TransactionsRepository()
      ..boxNameDefault = 'archives_ux_transactions'
      ..box = runtime.box<TransactionsModel>('archives_ux_transactions');
    transactions = TransactionsController(transactionsRepository)..start();
    locator.registerSingleton<TransactionsController>(transactions);

    final panelsRepository = PanelsRepository()
      ..box = runtime.box<PanelsModel>('archives_ux_panels');
    panels = PanelsController(panelsRepository, transactionsRepository)
      ..start();
    locator.registerSingleton<PanelsController>(panels);

    final watchersRepository = WatchersRepository()
      ..box = runtime.box<WatchersModel>('archives_ux_watchers');
    watchers = WatchersController(watchersRepository, cryptos)..start();
    locator.registerSingleton<WatchersController>(watchers);

    final settingsRepository = SettingsRepository()
      ..box = runtime.box<SettingsModel>('archives_ux_settings');
    settings = SettingsController(settingsRepository)..start();
    locator.registerSingleton<SettingsController>(settings);

    final archivesRepository = ArchivesRepository()
      ..box = runtime.box<ArchivesModel>('archives_ux_archives');
    archives = ArchivesController(archivesRepository)..start();
    locator.registerSingleton<ArchivesController>(archives);

    AppLayout.setActions = (_) {};
    AppLayout.setTitle = (_) {};
  });

  tearDown(() async {
    AppLayout.setActions = null;
    AppLayout.setTitle = null;
    archives.dispose();
    settings.dispose();
    watchers.dispose();
    panels.dispose();
    transactions.dispose();
    cryptos.dispose();
    rates.dispose();
    await runtime.dispose();
    await locator.reset();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        home: const Scaffold(body: ArchivesPage()),
      ),
    );
    await settleWidgets(tester);
  }

  testWidgets('asks for crypto data before archiving', (tester) async {
    cryptos.setCryptos([]);

    await pumpPage(tester);

    expect(find.text('Cryptocurrency data not available'), findsOneWidget);
    expect(
      find.text('You need to fetch the latest crypto list before archiving.'),
      findsOneWidget,
    );
    expect(find.text('Download'), findsOneWidget);
  });

  testWidgets('shows import-only empty state when no data can be archived', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(find.text('Import Archived Data'), findsOneWidget);
    expect(find.text('Import'), findsOneWidget);
    expect(find.text('Add New'), findsNothing);
  });

  testWidgets('archives and restores watcher data from the page', (
    tester,
  ) async {
    final source = _sourceWatcher();
    await watchers.add(source);
    expect(watchers.items, hasLength(1));
    final exportedData = await tester.runAsync(
      () => archives.populateData(ArchivesDataType.watchers),
    );
    expect(exportedData, isNotEmpty);

    await pumpPage(tester);

    await tester.tap(find.text('Add New'));
    await settleWidgets(tester);

    expect(find.text('Create New Archive'), findsOneWidget);
    await tester.tap(find.byType(DropdownMenu<String>));
    await settleWidgets(tester);
    await tester.tap(find.text('Rate Watchers Data'));
    await settleWidgets(tester);
    expect(find.text('Rate Watchers Data'), findsOneWidget);
    await tester.enterText(uxTextField(tester, 'Notes'), 'before restore');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Create'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await settleWidgets(tester);

    expect(find.text('Create New Archive'), findsNothing);
    expect(archives.items, hasLength(1));
    final archive = archives.items.single;
    expect(archive.typeEnum, ArchivesDataType.watchers);
    expect(archive.meta['notes'], 'before restore');
    expect((jsonDecode(archive.data) as List).single['wid'], source.wid);
    expect(find.text('Watchers'), findsOneWidget);
    expect(find.text('before restore'), findsOneWidget);

    await tester.runAsync(() => watchers.importDatabase('[]'));
    expect(watchers.items, isEmpty);

    await tester.tap(find.byTooltip('Restore archived Watchers data'));
    await settleWidgets(tester);
    await tester.tap(find.text('Restore'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await settleWidgets(tester);

    expect(watchers.items, hasLength(1));
    expect(watchers.items.single.wid, source.wid);
  });
}
