import '../../../core/abstracts/service.dart';
import '../../../core/decimal.dart';
import '../../../core/mixins/services/rateable.dart';
import 'model.dart';
import 'repository.dart';

class PanelsService extends CoreBaseService<PanelsModel, PanelsRepository> with CoreMixinsServicesRateable<PanelsModel, PanelsRepository> {
  PanelsService(super.repo);

  @override
  Future<PanelsModel?> processNewRate(PanelsModel tx, CoreDecimal newRate) async {
    if (newRate != tx.rate) {
      tx.setRate(newRate);
      return tx;
    }

    return null;
  }
}
