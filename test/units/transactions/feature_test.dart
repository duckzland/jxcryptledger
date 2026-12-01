import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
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

import '../../faker/hive.dart';
import '../../faker/ipc/client.dart';
import 'support.dart';

class _TestRatesController extends ChangeNotifier implements RatesController {
  @override
  void updateNeedRates() {}

  @override
  void addQueue(int sourceId, int targetId, {bool force = true}) {}

  @override
  Decimal getStoredRate(int sourceId, int targetId, {bool throwable = false}) =>
      Decimal.one;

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

void main() {
  final locator = GetIt.instance;
  late TransactionsTestContext context;
  late TransactionsTreeFixture tree;

  setUp(() async {
    await locator.reset();
    locator.registerSingleton<RatesController>(_TestRatesController());
    locator.registerSingleton<StateController>(_TestStateController());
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

  group('TransactionsModel', () {
    test('copyWith updates selected fields without changing the source', () {
      final copied = tree.leaf.copyWith(
        balance: d('75'),
        status: TransactionStatus.closed.index,
        meta: {'group_notes': 'copied'},
      );

      expect(copied.tid, tree.leaf.tid);
      expect(copied.pid, tree.leaf.pid);
      expect(copied.balance, d('75'));
      expect(copied.status, TransactionStatus.closed.index);
      expect(copied.meta, {'group_notes': 'copied'});
      expect(tree.leaf.balance, d('641.0698'));
      expect(tree.leaf.meta, isEmpty);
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
  });

  group('TransactionsController', () {
    test('compares canonical transactions across all model fields', () async {
      final controller = context.controller;
      await controller.init();

      expect(controller.isEqualToItems(tree.transactions), isTrue);
      expect(
        controller.isBothEqual(
          tree.leaf,
          tree.leaf.copyWith(meta: {'group_notes': 'different'}),
        ),
        isFalse,
      );
    });
  });

  group('TransactionsService', () {
    test('service reports rate pairs from the canonical tree', () async {
      final ratesRepository = RatesRepository()
        ..box = HiveBoxFaker<RatesModel>('rates_feature_test');
      await ratesRepository.init();

      final ratesService = RatesService(ratesRepository, SettingsRepository());
      locator.registerSingleton<RatesService>(ratesService);
      final service = TransactionsService(context.repository);
      await service.init();

      final result = measure(
        'getAllRateID',
        service.getAllRateID,
        warmups: 100,
        repetitions: 1000,
      );
      final rateIds = service.getAllRateID();

      expect(rateIds, containsAll(['2-1', '1-2']));
      reportPerformance('Transaction service', [result]);
      await service.dispose();
      await ratesService.dispose();
    });
  });
}
