import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/core/locator.dart';
import 'package:jxledger/features/watchboard/tickers/controller.dart';
import 'package:jxledger/features/watchboard/tickers/model.dart';
import 'package:jxledger/features/watchboard/tickers/repository.dart';

import '../../faker/runtime.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final locator = CoreLocator.get;

  tearDown(() {
    locator.reset();
  });

  test('models, copies, formats, and persists tickers', () async {
    final runtime = await bootTestRuntime();
    final repository = TickersRepository()..box = runtime.box<TickersModel>('watchboards_units_tickers');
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
}
