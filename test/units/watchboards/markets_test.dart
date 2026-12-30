import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/core/decimal.dart';
import 'package:jxledger/core/locator.dart';
import 'package:jxledger/features/watchboard/markets/adapter.dart';
import 'package:jxledger/features/watchboard/markets/controller.dart';
import 'package:jxledger/features/watchboard/markets/model.dart';
import 'package:jxledger/features/watchboard/markets/repository.dart';
import 'package:jxledger/ipc/protocol/reader.dart';
import 'package:jxledger/ipc/protocol/writer.dart';

import '../../faker/runtime.dart';
import '../../support/units.dart';

MarketsModel _market({
  String tid = 'bitcoin',
  String name = 'Bitcoin',
  String symbol = 'BTC',
  int rank = 1,
  CoreDecimal? price,
  CoreDecimal? percent24h,
  CoreDecimal? marketCap,
  CoreDecimal? dominance,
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
  final locator = CoreLocator.get;

  tearDown(() {
    locator.reset();
  });

  test('validates and formats market records', () {
    expect(() => _market(tid: ''), throwsA(isA<ValidationException>()));
    expect(() => _market(name: ''), throwsA(isA<ValidationException>()));
    expect(() => _market(symbol: ''), throwsA(isA<ValidationException>()));
    expect(() => _market(rank: -1), throwsA(isA<ValidationException>()));
    expect(() => _market(price: d('-1')), throwsA(isA<ValidationException>()));
    expect(() => _market(dominance: d('-1')), throwsA(isA<ValidationException>()));

    final btc = _market();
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
    final repository = MarketsRepository()..box = runtime.box<MarketsModel>('watchboards_units_markets');
    final btc = _market();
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
    expect(decoded.totalSupply, CoreDecimal.zero);

    controller.dispose();
    await runtime.dispose();
  });
}
