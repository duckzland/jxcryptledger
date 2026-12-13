import '../../../app/exceptions.dart';
import '../../../core/locator.dart';
import '../../cryptos/repository.dart';

mixin RatesMixinsHelper {
  CryptosRepository get cryptosRepo => CoreLocator.getit<CryptosRepository>();

  late final Set<int> validCryptoIds = cryptosRepo.extract().map((c) => c.uuid).toSet();

  bool isValidPair(int sourceId, int targetId) {
    if (sourceId <= 0 || targetId <= 0) return false;
    if (sourceId == targetId) return false;
    if (validCryptoIds.isEmpty) return false;

    return validCryptoIds.contains(sourceId) && validCryptoIds.contains(targetId);
  }

  void validateIds(int sourceId, int targetId) {
    if (!isValidPair(sourceId, targetId)) {
      throw NetworkingException(
        AppErrorCode.netInvalidRatePayload,
        'Invalid rate pair: $sourceId -> $targetId',
        "One of the selected cryptocurrencies is not valid.",
      );
    }
  }
}
