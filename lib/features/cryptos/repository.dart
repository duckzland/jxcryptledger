import '../../core/abstracts/repository.dart';
import '../../core/mixins/repositories/filterable.dart';
import 'model.dart';

class CryptosRepository extends CoreBaseRepository<CryptosModel> with CoreMixinsRepositoriesFilterable<CryptosModel> {
  @override
  String get boxName => 'cryptos_box';

  Map<int, String>? _symbolCache;
  Set<int>? _idCache;
  Map<String, int>? _symbolToIdCache;

  @override
  void onAction() {
    _symbolCache = null;
    _idCache = null;
    _symbolToIdCache = null;
  }

  @override
  CryptosModel? get(String id) {
    final key = int.tryParse(id);
    if (key == null) return null;
    return box.get(key);
  }

  Set<int> getIdMap() {
    return _idCache ??= {for (final c in box.values.cast<CryptosModel>()) c.uuid};
  }

  Map<int, String> getSymbolMap() {
    return _symbolCache ??= {for (final c in box.values.cast<CryptosModel>()) c.uuid: c.symbol};
  }

  String? getSymbol(int id) {
    return getSymbolMap()[id];
  }

  Map<String, int> getSymbolToIdMap() {
    return _symbolToIdCache ??= {for (final c in box.values.cast<CryptosModel>()) c.symbol: c.uuid};
  }

  int? getIdBySymbol(String symbol) {
    return getSymbolToIdMap()[symbol];
  }
}
