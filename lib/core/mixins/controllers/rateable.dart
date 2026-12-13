import 'package:decimal/decimal.dart';

import '../../../features/rates/controller.dart';
import '../../abstracts/controller.dart';
import '../../abstracts/models/with_id.dart';
import '../../abstracts/models/rateable.dart';
import '../../abstracts/repository.dart';
import '../../locator.dart';

mixin CoreMixinsControllersRateable<T extends CoreModelWithId, R extends CoreBaseRepository<T>> on CoreBaseController<T, R> {
  final RatesController rateableController = CoreLocator.getit<RatesController>();

  @override
  void load() {
    rateableController.updateNeedRates();
    super.load();
  }

  @override
  Future<void> add(T tx) async {
    final rx = tx as CoreModelRateable;
    rateableController.addQueue(rx.srId, rx.rrId);
    await repo.add(tx);
    load();
  }

  @override
  Future<void> update(T tx) async {
    final rx = tx as CoreModelRateable;
    rateableController.addQueue(rx.srId, rx.rrId);
    await repo.update(tx);
    load();
  }

  void scheduleRates() {
    load();
    final seen = <(int, int)>{};

    for (final tx in items) {
      final rx = tx as CoreModelRateable;
      if (rx.srId == rx.rrId) continue;

      final pair = (rx.srId, rx.rrId);
      if (!seen.contains(pair) && !seen.contains((rx.rrId, rx.srId))) {
        seen.add(pair);
        rateableController.addQueue(rx.srId, rx.rrId);
      }
    }
  }

  Future<void> onRatesUpdated() async {
    List<T> payload = [];

    for (final tx in items) {
      final rx = tx as CoreModelRateable;
      final current = rateableController.getStoredRate(rx.srId, rx.rrId);
      if (current == Decimal.fromInt(-9999)) {
        rateableController.addQueue(rx.srId, rx.rrId);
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
    await rateableController.refreshRates();
    load();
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
