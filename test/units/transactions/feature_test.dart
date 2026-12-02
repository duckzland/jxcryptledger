import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/rates/model.dart';
import 'package:jxledger/features/rates/repository.dart';
import 'package:jxledger/features/rates/service.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/service.dart';
import 'package:jxledger/ipc/client.dart';
import 'package:jxledger/ipc/server.dart';
import 'package:jxledger/system/settings/repository.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../faker/controllers.dart';
import '../../faker/hive.dart';
import '../../faker/ipc/client.dart';
import 'support.dart';

void main() {
  final List<PerformanceResult> report = [];
  final locator = GetIt.instance;
  late TransactionsTestContext context;
  late TransactionsTreeFixture tree;

  setUp(() async {
    await locator.reset();
    locator.registerSingleton<RatesController>(RatesControllerFaker(defaultRate: d('1')));
    locator.registerSingleton<StateController>(StateControllerFaker());
    locator.registerSingleton<IpcClient>(IpcClientFaker());
    locator.registerSingleton<IpcServer>(IpcServer());
    context = await TransactionsTestContext.open('transactions_feature_test');
    tree = TransactionsTreeFixture.complex();
    await context.seed(tree.transactions);
  });

  tearDown(() async {
    await context.close();
    await locator.reset();
  });

  tearDownAll(() {
    if (report.isNotEmpty) {
      reportPerformance('Transaction Feature Test', report);
    }
  });

  group('TransactionsModel', () {
    test('copyWith updates selected fields without changing the source', () {
      final copied = tree.leaf.copyWith(balance: d('75'), status: TransactionStatus.closed.index, meta: {'group_notes': 'copied'});

      expect(copied.tid, tree.leaf.tid);
      expect(copied.pid, tree.leaf.pid);
      expect(copied.balance, d('75'));
      expect(copied.status, TransactionStatus.closed.index);
      expect(copied.meta, {'group_notes': 'copied'});
      expect(tree.leaf.balance, d('641.0698'));
      expect(tree.leaf.meta, isEmpty);
    });

    test('JSON round-trip keeps crypto amounts limited to 18 decimals', () {
      final json = tree.maxRoot.toJson();

      expect(json['srAmount'], '2107.101839214921620106');
      expect(json['rrAmount'], '0.127266191291089153');
      expect(json['balance'], '0.127266191291089153');

      final restored = TransactionsModel.fromJson(json);
      expect(restored.srAmount, d('2107.101839214921620106'));
      expect(restored.rrAmount, d('0.127266191291089153'));
      expect(restored.balance, d('0.127266191291089153'));

      report.add(measure('toJson', () => tree.maxRoot.toJson()));
      report.add(measure('fromJson', () => TransactionsModel.fromJson(json)));
    });
  });

  group('TransactionsAdapter', () {
    test('adapter round-trips canonical decimals and metadata', () async {
      final serialized = tree.tx3.copyWith(meta: {'group_notes': 'kept'});
      await context.hiveBox.put(serialized.tid, serialized);

      final stored = context.hiveBox.get(serialized.tid)!;
      expect(stored.srAmount, d('774.48'));
      expect(stored.rrAmount, d('577.346'));
      expect(stored.balance, d('159.35'));
      expect(stored.noteText, 'kept');
    });

    test('adapter persists normalized crypto amounts', () async {
      final source = tree.maxRoot;
      await context.hiveBox.put(source.tid, source);

      final stored = context.hiveBox.get(source.tid)!;
      expect(stored.rrAmount, d('0.127266191291089153'));
      expect(stored.balance, d('0.127266191291089153'));
    });
  });

  group('TransactionsController', () {
    test('compares canonical transactions across all model fields', () async {
      final controller = context.controller;
      await controller.init();

      expect(controller.isEqualToItems(tree.transactions), isTrue);
      expect(controller.isBothEqual(tree.leaf, tree.leaf.copyWith(meta: {'group_notes': 'different'})), isFalse);

      report.add(measure('isEqualToItems', () => controller.isEqualToItems(tree.transactions)));
      report.add(measure('isBothEqual', () => controller.isBothEqual(tree.leaf, tree.leaf.copyWith(meta: {'group_notes': 'different'}))));
    });
  });

  group('TransactionsService', () {
    test('service reports rate pairs from the canonical tree', () async {
      final ratesRepository = RatesRepository()..box = HiveBoxFaker<RatesModel>('rates_feature_test');
      await ratesRepository.init();

      final ratesService = RatesService(ratesRepository, SettingsRepository());
      locator.registerSingleton<RatesService>(ratesService);
      final service = TransactionsService(context.repository);
      await service.init();

      report.add(measure('getAllRateID', service.getAllRateID));
      final rateIds = service.getAllRateID();

      expect(rateIds, containsAll(['2-1', '1-2']));

      await service.dispose();
      await ratesService.dispose();
    });
  });
}
