import '../../core/abstracts/repository.dart';
import '../../core/memoizer.dart';
import '../../core/mixins/repositories/filterable.dart';
import 'model.dart';

enum CryptosRepositoryCacheKey { symbolToId }

class CryptosRepository extends CoreBaseRepository<CryptosModel> with CoreMixinsRepositoriesFilterable<CryptosModel> {
  @override
  String get boxName => 'cryptos_box';

  final _cache = CoreMemoizer<CryptosRepositoryCacheKey>();

  @override
  void onAction() {
    _cache.invalidate();
  }

  @override
  CryptosModel? get(String id) {
    final key = int.tryParse(id);
    if (key == null) return null;
    return box.get(key);
  }

  bool hasId(int id) => box.containsKey(id);

  Iterable<int> get ids => box.keys.cast<int>();

  String? getSymbol(int id) => box.get(id)?.symbol;

  Map<String, int> getSymbolToIdMap() {
    return _cache.getOrCompute('__global__', CryptosRepositoryCacheKey.symbolToId, () {
      return {for (final c in box.values.cast<CryptosModel>()) c.symbol: c.uuid};
    });
  }

  int? getIdBySymbol(String symbol) => getSymbolToIdMap()[symbol];
}
