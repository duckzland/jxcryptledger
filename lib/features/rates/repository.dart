import '../../core/abstracts/repository.dart';
import 'model.dart';

class RatesRepository extends CoreBaseRepository<RatesModel> {
  @override
  String get boxName => 'rates_box';
}
