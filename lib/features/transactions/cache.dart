import '../../core/decimal.dart';
import 'calculations.dart';
import 'model.dart';

enum TransactionsCapability {
  tradable,
  closable,
  deletable,
  updatable,
  refundable,
  finalizable,
  hasLeaf,
  hasTradeableLeaf,
  hasFinalizable,
  hasDeletableRoot,
  hasClosableLeaf,
  closedTerminals,
}

class TransactionsCache {
  final _calc = TransactionCalculation();

  final Map<String, int> _cache = {};
  final Map<String, CoreDecimal> _compoundCache = {};
  final Map<String, CoreDecimal> _capitalCache = {};

  bool get isEmpty => _cache.isEmpty && _compoundCache.isEmpty && _capitalCache.isEmpty;

  bool? get(String tid, TransactionsCapability capability) {
    final mask = _cache[tid];
    if (mask == null) return null;

    final computedBit = 1 << (capability.index * 2);
    if ((mask & computedBit) == 0) return null;

    final valueBit = 1 << (capability.index * 2 + 1);
    return (mask & valueBit) != 0;
  }

  void set(String tid, TransactionsCapability capability, bool value) {
    final computedBit = 1 << (capability.index * 2);
    final valueBit = 1 << (capability.index * 2 + 1);
    final mask = _cache[tid] ?? 0;

    _cache[tid] = mask | computedBit | (value ? valueBit : 0);
  }

  CoreDecimal getCompoundedGain(
    TransactionsModel tx, {
    required Map<String, TransactionsModel> byTid,
    required Map<String, Map<String, TransactionsModel>> byRid,
  }) {
    final rootId = tx.isRoot ? tx.tid : tx.rid;
    final branchMap = byRid[rootId] ?? byTid;

    return _compoundCache[tx.tid] ??= _calc.totalCompoundedProfitLoss(tx, txsMap: branchMap);
  }

  CoreDecimal getCapitalUsed(
    TransactionsModel tx, {
    required Map<String, TransactionsModel> byTid,
    required Map<String, List<TransactionsModel>> byPid,
    required Map<String, Map<String, TransactionsModel>> byRid,
  }) {
    final rootId = tx.isRoot ? tx.tid : tx.rid;
    final branchMap = byRid[rootId];

    return _capitalCache[tx.tid] ??= _calc.totalCapitalUsed(
      tx,
      txsMap: (branchMap == null || branchMap.isEmpty) ? byTid : branchMap,
      txsByParent: byPid,
    );
  }

  void invalidate() {
    _cache.clear();
    _compoundCache.clear();
    _capitalCache.clear();
  }
}
