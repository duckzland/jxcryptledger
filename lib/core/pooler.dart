import 'dart:async';

import '../features/rates/service.dart';
import '../features/transactions/service.dart';
import '../features/watchboard/panels/service.dart';
import '../features/watchboard/tickers/service.dart';
import '../features/watchboard/markets/service.dart';
import '../features/watchers/service.dart';
import '../app/router.dart';

import 'locator.dart';
import 'mode.dart';
import 'log.dart';

class CorePooler {
  Timer? _everyMinutesWorker;
  Timer? _everyFiveMinutesWorker;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;

    final rates = CoreLocator.getit<RatesService>();
    final panels = CoreLocator.getit<PanelsService>();
    final watchers = CoreLocator.getit<WatchersService>();
    final tickers = CoreLocator.getit<TickersService>();
    final transactions = CoreLocator.getit<TransactionsService>();
    final market = CoreLocator.getit<MarketsService>();

    logln("Cleaning old rates.", "POOLER");
    rates.cleanupOldRates();

    logln("Registering used rates.", "POOLER");
    panels.scheduleRates();
    watchers.scheduleRates();
    transactions.scheduleRates();

    _everyMinutesWorker = Timer.periodic(Duration(minutes: 1), (_) async {
      bool mustAlwaysFetchRate = false;

      if (!CoreMode.isServer) {
        final current = AppRouter.router.routerDelegate.currentConfiguration.uri.toString();
        if (current == "/tools") {
          mustAlwaysFetchRate = true;
        }
      }

      final pxs = panels.getAllRateID();
      final wxs = watchers.getAllRateID();
      final txs = transactions.getAllRateID();
      final uxs = [...pxs, ...wxs, ...txs];

      if (uxs.isNotEmpty) {
        logln("Trying to clean old rates", "POOLER");
        final rxs = rates.extract();
        for (final rx in rxs) {
          final key = '${rx.sourceId}-${rx.targetId}';
          if (!uxs.contains(key)) {
            await rates.deleteById(rx.sourceId, rx.targetId);
          }
        }
      }

      if (!panels.isEmpty() || !watchers.isEmpty() || !transactions.isEmpty() || mustAlwaysFetchRate) {
        logln("Refreshing transactions rates", "POOLER");
        await rates.refreshRates();
      }

      if (!watchers.isEmpty()) {
        logln("Processing watchers", "POOLER");
        await watchers.onRatesUpdated();
      }

      if (!panels.isEmpty()) {
        logln("Processing panels", "POOLER");
        await panels.onRatesUpdated();
      }

      if (!panels.isEmpty()) {
        logln("Refreshing tickers rates", "POOLER");
        await tickers.refreshRates();
      }
    });

    _everyFiveMinutesWorker = Timer.periodic(Duration(minutes: 5), (_) async {
      logln("Refreshing market rates", "POOLER");
      await market.refreshRates();
    });
  }

  void stop() {
    _everyFiveMinutesWorker?.cancel();
    _everyFiveMinutesWorker = null;

    _everyMinutesWorker?.cancel();
    _everyMinutesWorker = null;

    _started = false;
  }
}
