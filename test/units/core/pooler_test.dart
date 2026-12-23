import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/core/locator.dart';
import 'package:jxledger/core/pooler.dart';
import 'package:jxledger/features/rates/service.dart';
import 'package:jxledger/features/transactions/service.dart';
import 'package:jxledger/features/watchboard/panels/service.dart';
import 'package:jxledger/features/watchboard/tickers/service.dart';
import 'package:jxledger/features/watchboard/markets/service.dart';
import 'package:jxledger/features/watchers/service.dart';

void main() {
  final locator = CoreLocator.getit;

  tearDown(() => locator.reset());

  test('pooler starts scheduled services once and stops timers', () {
    final rates = _RatesServiceFake();
    final panels = _PanelsServiceFake();
    final watchers = _WatchersServiceFake();
    final tickers = _TickersServiceFake();
    final transactions = _TransactionsServiceFake();
    final markets = _MarketsServiceFake();

    locator.registerSingleton<RatesService>(rates);
    locator.registerSingleton<PanelsService>(panels);
    locator.registerSingleton<WatchersService>(watchers);
    locator.registerSingleton<TickersService>(tickers);
    locator.registerSingleton<TransactionsService>(transactions);
    locator.registerSingleton<MarketsService>(markets);

    final pooler = CorePooler();
    pooler.start();
    pooler.start();

    expect(panels.scheduleCount, 1);
    expect(watchers.scheduleCount, 1);
    expect(transactions.scheduleCount, 1);

    pooler.stop();
    pooler.stop();
  });
}

// @TODO: These faker must go and use the actual services for good testing.
class _RatesServiceFake implements RatesService {
  @override
  Future<void> cleanupOldRates({Duration olderThan = const Duration(days: 1)}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PanelsServiceFake implements PanelsService {
  int scheduleCount = 0;

  @override
  void scheduleRates() => scheduleCount++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WatchersServiceFake implements WatchersService {
  int scheduleCount = 0;

  @override
  void scheduleRates() => scheduleCount++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TickersServiceFake implements TickersService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TransactionsServiceFake implements TransactionsService {
  int scheduleCount = 0;

  @override
  void scheduleRates() => scheduleCount++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MarketsServiceFake implements MarketsService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
