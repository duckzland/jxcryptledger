import '../../../core/locator.dart';
import '../../cryptos/repository.dart';

mixin RatesMixinsHelper {
  CryptosRepository get cryptosRepo => CoreLocator.getit<CryptosRepository>();

  Set<int> get validCryptoIds => cryptosRepo.getIdMap();

  bool isValidPair(int sourceId, int targetId) {
    if (sourceId <= 0 || targetId <= 0) return false;
    if (sourceId == targetId) return false;
    if (validCryptoIds.isEmpty) return false;

    return validCryptoIds.contains(sourceId) && validCryptoIds.contains(targetId);
  }
}
