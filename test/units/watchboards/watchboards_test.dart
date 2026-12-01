import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/features/watchboard/markets/adapter.dart';
import 'package:jxledger/features/watchboard/markets/controller.dart';
import 'package:jxledger/features/watchboard/markets/model.dart';
import 'package:jxledger/features/watchboard/markets/repository.dart';
import 'package:jxledger/features/watchboard/panels/controller.dart';
import 'package:jxledger/features/watchboard/panels/model.dart';
import 'package:jxledger/features/watchboard/panels/repository.dart';
import 'package:jxledger/features/watchboard/tickers/controller.dart';
import 'package:jxledger/features/watchboard/tickers/model.dart';
import 'package:jxledger/features/watchboard/tickers/repository.dart';
import 'package:jxledger/features/transactions/controller.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/repository.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/ipc/protocol/reader.dart';
import 'package:jxledger/ipc/protocol/writer.dart';

import '../../faker/runtime.dart';
import '../../faker/controllers.dart';
import '../../support/units.dart';
import '../transactions/support.dart';

PanelsModel panel({
  String tid = 'panel-1',
  Decimal? srAmount,
  int srId = 1,
  int rrId = 2,
  int digit = 8,
  Decimal? rate,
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

MarketsModel market({
  String tid = 'bitcoin',
  String name = 'Bitcoin',
  String symbol = 'BTC',
  int rank = 1,
  Decimal? price,
  Decimal? percent24h,
  Decimal? marketCap,
  Decimal? dominance,
  Map<String, dynamic>? meta,
}) => MarketsModel(
  tid: tid,
  name: name,
  symbol: symbol,
  rank: rank,
  isInfinite: false,
  price: price ?? d('65000'),
  percent1h: d('0.1'),
  percent24h: percent24h ?? d('2.5'),
  percent7d: d('5'),
  percent30d: d('10'),
  marketCap: marketCap ?? d('1250000000000'),
  dominance: dominance ?? d('52.4'),
  meta: meta,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final locator = GetIt.instance;

  tearDown(() async {
    await locator.reset();
  });

  group('watchboard panels', () {
    test('validates model fields and exposes precision, status, and JSON', () {
      expect(() => panel(tid: ''), throwsA(isA<ValidationException>()));
      expect(() => panel(tid: '0'), throwsA(isA<ValidationException>()));
      expect(
        () => panel(srAmount: Decimal.zero),
        throwsA(isA<ValidationException>()),
      );
      expect(() => panel(srId: 0), throwsA(isA<ValidationException>()));
      expect(() => panel(rrId: 0), throwsA(isA<ValidationException>()));
      expect(() => panel(digit: 1), throwsA(isA<ValidationException>()));
      expect(
        () => panel(srId: 2, rrId: 2),
        throwsA(isA<ValidationException>()),
      );

      final original = panel(
        srAmount: d('100.1234567890123456789'),
        rate: d('63.8281234567890123456'),
        order: 4,
        meta: {'txLink': 'active-screen-1-2'},
      );
      original.setRate(d('63.9281234567890123456'));

      expect(original.status, 1);
      expect(original.oldRate, d('63.8281234567890123456'));
      expect(original.isLinked, isTrue);
      expect(
        PanelsModel.fromJson(original.toJson()).toJson(),
        original.toJson(),
      );

      original.setRate(d('63.9281234567890123456000000001'));
      expect(original.rate, d('63.9281234567890123456000000001'));
    });

    test('persists Decimal values and uses a real panel controller', () async {
      final runtime = await bootTestRuntime();
      locator.registerSingleton<RatesController>(RatesControllerFaker());
      final transactionsRepository = TransactionsRepository()
        ..boxNameDefault = 'watchboards_units_transactions'
        ..box = runtime.box<TransactionsModel>(
          'watchboards_units_transactions',
        );
      final transactionController = TransactionsController(
        transactionsRepository,
      )..start();
      locator.registerSingleton<TransactionsController>(transactionController);

      final panelRepository = PanelsRepository()
        ..box = runtime.box<PanelsModel>('watchboards_units_panels');
      final controller = PanelsController(
        panelRepository,
        transactionsRepository,
      )..start();

      final precise = panel(
        srAmount: d('100.1234567890123456789'),
        rate: d('63.8281234567890123456'),
      );
      await controller.update(precise);

      expect(
        panelRepository.get(precise.tid)!.srAmount,
        d('100.1234567890123456789'),
      );
      expect(
        panelRepository.get(precise.tid)!.rate,
        d('63.8281234567890123456'),
      );
      expect(controller.nextHighestOrder(), 1);
      expect(controller.hasLinked(), isFalse);

      await controller.update(
        panel(
          tid: 'panel-linked',
          order: 3,
          meta: {'txLink': 'active-screen-1-2'},
        ),
      );
      expect(controller.hasLinked(), isTrue);
      expect(controller.getLinked('active-screen-1-2')!.tid, 'panel-linked');
      await controller.wipeLinked();
      expect(controller.hasLinked(), isFalse);

      controller.dispose();
      transactionController.dispose();
      await runtime.dispose();
    });
  });

  group('watchboard tickers', () {
    test('models, copies, formats, and persists tickers', () async {
      final runtime = await bootTestRuntime();
      final repository = TickersRepository()
        ..box = runtime.box<TickersModel>('watchboards_units_tickers');
      final controller = TickersController(repository)..start();

      final ticker = TickersModel(
        tid: 'market-cap',
        type: TickerType.marketCap.index,
        format: TickerFormat.shortCurrency.index,
        title: 'Market Cap',
        order: 0,
        value: '1250000000000',
      );
      await controller.update(ticker);

      expect(ticker.formatValue(ticker.value), '1.25T');
      expect(ticker.copyWith(value: '42').value, '42');
      expect(controller.items.single.value, '1250000000000');

      await controller.populate(fetchRate: false);
      expect(controller.items.length, greaterThan(1));

      controller.dispose();
      await runtime.dispose();
    });
  });

  group('watchboard markets', () {
    test('validates and formats market records', () {
      expect(() => market(tid: ''), throwsA(isA<ValidationException>()));
      expect(() => market(name: ''), throwsA(isA<ValidationException>()));
      expect(() => market(symbol: ''), throwsA(isA<ValidationException>()));
      expect(() => market(rank: -1), throwsA(isA<ValidationException>()));
      expect(() => market(price: d('-1')), throwsA(isA<ValidationException>()));
      expect(
        () => market(dominance: d('-1')),
        throwsA(isA<ValidationException>()),
      );

      final btc = market();
      expect(btc.rankText, '1');
      expect(btc.priceText, '65,000');
      expect(btc.percent24hText, '2.5');
      expect(btc.marketCapText, '1.25T');
      expect(btc.dominanceText, '52.4');
      expect(btc.isStableCoin, isFalse);

      final roundTrip = MarketsModel.fromMap(btc.toMap());
      expect(roundTrip.toMap(), btc.toMap());
    });

    test('round-trips market adapter and controller repository', () async {
      final runtime = await bootTestRuntime();
      final repository = MarketsRepository()
        ..box = runtime.box<MarketsModel>('watchboards_units_markets');
      final btc = market();
      await repository.box.replace([btc]);

      final controller = MarketsController(repository)..start();
      expect(controller.items.single.toMap(), btc.toMap());

      final writer = IpcWriter();
      MarketsAdapter().write(writer, btc);
      final decoded = MarketsAdapter().read(IpcReader(writer.toBytes()));
      expect(decoded.tid, btc.tid);
      expect(decoded.name, btc.name);
      expect(decoded.price, btc.price);
      expect(decoded.percent24h, btc.percent24h);
      expect(decoded.marketCap, btc.marketCap);
      expect(decoded.dominance, btc.dominance);
      expect(decoded.totalSupply, Decimal.zero);

      controller.dispose();
      await runtime.dispose();
    });
  });
}
