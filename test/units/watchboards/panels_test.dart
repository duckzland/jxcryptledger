import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/core/decimal.dart';
import 'package:jxledger/core/locator.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/transactions/controller.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/repository.dart';
import 'package:jxledger/features/watchboard/panels/controller.dart';
import 'package:jxledger/features/watchboard/panels/model.dart';
import 'package:jxledger/features/watchboard/panels/repository.dart';

import '../../faker/controllers.dart';
import '../../faker/runtime.dart';
import '../../support/units.dart';
import '../../support/performance.dart';

PanelsModel _panel({
  String tid = 'panel-1',
  CoreDecimal? srAmount,
  int srId = 1,
  int rrId = 2,
  int digit = 8,
  CoreDecimal? rate,
  int? order,
  Map<String, dynamic>? meta,
}) => PanelsModel(
  tid: tid,
  srAmount: srAmount ?? d('100'),
  srId: srId,
  rrId: rrId,
  digit: digit,
  rate: rate ?? d('2.5'),
  order: order,
  meta: meta,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final List<PerformanceResult> report = [];
  final locator = CoreLocator.get;

  tearDown(() {
    locator.reset();
  });

  tearDownAll(() {
    if (report.isNotEmpty) {
      reportPerformance('Watchboard Panels Test', report);
    }
  });

  test('validates model fields and exposes precision, status, and JSON', () {
    expect(() => _panel(tid: ''), throwsA(isA<ValidationException>()));
    expect(() => _panel(tid: '0'), throwsA(isA<ValidationException>()));
    expect(() => _panel(srAmount: CoreDecimal.zero), throwsA(isA<ValidationException>()));
    expect(() => _panel(srId: 0), throwsA(isA<ValidationException>()));
    expect(() => _panel(rrId: 0), throwsA(isA<ValidationException>()));
    expect(() => _panel(digit: 1), throwsA(isA<ValidationException>()));
    expect(() => _panel(srId: 2, rrId: 2), throwsA(isA<ValidationException>()));

    final original = _panel(
      srAmount: d('100.1234567890123456789'),
      rate: d('63.8281234567890123456'),
      order: 4,
      meta: {'txLink': 'active-screen-1-2'},
    );
    original.setRate(d('63.9281234567890123456'));

    expect(original.status, 1);
    expect(original.oldRate, d('63.8281234567890123456'));
    expect(original.isLinked, isTrue);
    expect(PanelsModel.fromJson(original.toJson()).toJson(), original.toJson());

    original.setRate(d('63.9281234567890123456000000001'));
    expect(original.rate, d('63.9281234567890123456000000001'));

    final jsonMap = original.toJson();
    report.add(measure('PanelsModel.setRate', () => original.setRate(d('64.1234567890123456789'))));
    report.add(measure('PanelsModel.toJson', () => original.toJson()));
    report.add(measure('PanelsModel.fromJson', () => PanelsModel.fromJson(jsonMap)));
  });

  test('persists CoreDecimal values and uses a real panel controller', () async {
    final runtime = await bootTestRuntime();
    locator.registerSingleton<RatesController>(RatesControllerFaker());
    final transactionsRepository = TransactionsRepository()
      ..boxNameDefault = 'watchboards_units_transactions'
      ..box = runtime.box<TransactionsModel>('watchboards_units_transactions');
    final transactionController = TransactionsController(transactionsRepository)..start();
    locator.registerSingleton<TransactionsController>(transactionController);

    final panelRepository = PanelsRepository()..box = runtime.box<PanelsModel>('watchboards_units_panels');
    final controller = PanelsController(panelRepository, transactionsRepository)..start();

    final precise = _panel(srAmount: d('100.1234567890123456789'), rate: d('63.8281234567890123456'));
    await controller.update(precise);

    expect(panelRepository.get(precise.tid)!.srAmount, d('100.1234567890123456789'));
    expect(panelRepository.get(precise.tid)!.rate, d('63.8281234567890123456'));
    expect(controller.nextHighestOrder(), 10000001);
    expect(controller.hasLinked(), isFalse);

    await controller.update(_panel(tid: 'panel-linked', order: 3, meta: {'txLink': 'active-screen-1-2'}));
    expect(controller.hasLinked(), isTrue);
    expect(controller.getLinked('active-screen-1-2')!.tid, 'panel-linked');

    for (int i = 0; i < 40; i++) {
      await controller.update(_panel(tid: 'panel-bench-$i', order: i, meta: i.isEven ? {'txLink': 'link-$i'} : null));
    }

    report.add(measure('PanelsController.nextHighestOrder (40)', () => controller.nextHighestOrder()));
    report.add(measure('PanelsController.hasLinked (40)', () => controller.hasLinked()));
    report.add(measure('PanelsController.getLinked (40)', () => controller.getLinked('link-38')));

    await controller.wipeLinked();
    expect(controller.hasLinked(), isFalse);

    controller.dispose();
    transactionController.dispose();
    await runtime.dispose();
  });
}
