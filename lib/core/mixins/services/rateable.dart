import 'package:decimal/decimal.dart';

import '../../../features/rates/service.dart';
import '../../abstracts/models/rateable.dart';
import '../../abstracts/models/with_id.dart';
import '../../abstracts/repository.dart';
import '../../abstracts/service.dart';
import '../../locator.dart';

mixin CoreMixinsServicesRateable<T extends CoreModelWithId, R extends CoreBaseRepository<T>> on CoreBaseService<T, R> {
  final RatesService rateableService = CoreLocator.getit<RatesService>();

  @override
  Future<void> add(T tx) async {
    final rx = tx as CoreModelRateable;
    rateableService.addQueue(rx.srId, rx.rrId);
    await repo.add(tx);
  }

  @override
  Future<void> update(T tx) async {
    final rx = tx as CoreModelRateable;
    rateableService.addQueue(rx.srId, rx.rrId);
    await repo.update(tx);
  }

  void scheduleRates() {
    for (final id in getAllRateID()) {
      final parts = id.split('-');
      rateableService.addQueue(int.parse(parts[0]), int.parse(parts[1]));
    }
  }

  Future<void> onRatesUpdated() async {
    final items = repo.extract();
    List<T> payload = [];

    for (final tx in items) {
      final rx = tx as CoreModelRateable;
      final current = rateableService.getStoredRate(rx.srId, rx.rrId);
      if (current == Decimal.fromInt(-9999)) {
        rateableService.addQueue(rx.srId, rx.rrId);
        continue;
      }

      final p = await processNewRate(tx, current);
      if (p != null) {
        payload.add(p);
      }
    }

    if (payload.isNotEmpty) {
      await repo.addAll(payload);
      load();
    }
  }

  Future<T?> processNewRate(T tx, Decimal newRate) async {
    return null;
  }

  Future<void> refreshRates() async {
    await rateableService.refreshRates();
  }

  List<String> getAllRateID() {
    final ids = <String>[];
    final seen = <(int, int)>{};
    final items = repo.extract();

    for (final tx in items) {
      final rx = tx as CoreModelRateable;
      if (!rx.isRateable) continue;

      final a = rx.srId;
      final b = rx.rrId;
      if (a == b) continue;

      if (!seen.contains((a, b)) && !seen.contains((b, a))) {
        seen.add((a, b));
        ids.add("$a-$b");
      }
    }

    return ids;
  }
}
