import '../../../core/locator.dart';
import '../../cryptos/repository.dart';

mixin RatesMixinsHelper {
  CryptosRepository get cryptosRepo => CoreLocator.getit<CryptosRepository>();

  bool isValidPair(int sourceId, int targetId) {
    if (sourceId <= 0 || targetId <= 0) return false;
    if (sourceId == targetId) return false;
    if (cryptosRepo.isEmpty()) return false;

    return cryptosRepo.hasId(sourceId) && cryptosRepo.hasId(targetId);
  }
}
