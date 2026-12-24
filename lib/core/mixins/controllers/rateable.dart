import '../../../features/rates/controller.dart';
import '../../abstracts/controller.dart';
import '../../abstracts/models/with_id.dart';
import '../../abstracts/models/rateable.dart';
import '../../abstracts/repository.dart';
import '../../locator.dart';

mixin CoreMixinsControllersRateable<T extends CoreModelWithId, R extends CoreBaseRepository<T>> on CoreBaseController<T, R> {
  final RatesController rateableController = CoreLocator.get<RatesController>();

  @override
  void load() {
    rateableController.updateNeedRates();
    super.load();
  }

  @override
  Future<void> add(T tx) async {
    final rx = tx as CoreModelRateable;
    rateableController.addQueue(rx.srId, rx.rrId);
    await super.add(tx);
  }

  @override
  Future<void> update(T tx) async {
    final rx = tx as CoreModelRateable;
    rateableController.addQueue(rx.srId, rx.rrId);
    await super.update(tx);
  }
}
