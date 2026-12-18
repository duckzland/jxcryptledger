enum TransactionsCacheKey {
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
  compoundedGain,
  capitalUsed,
  tradableLeaves,
  finalizedLeaves,
  branchWithTarget,
}

class TransactionsCache {
  final Map<String, Map<TransactionsCacheKey, Object>> _cache = {};

  bool get isEmpty => _cache.isEmpty;
  int get length => _cache.length;

  T? get<T>(String tid, TransactionsCacheKey capability) {
    return _cache[tid]?[capability] as T?;
  }

  void set(String tid, TransactionsCacheKey capability, Object value) {
    (_cache[tid] ??= {})[capability] = value;
  }

  T getOrCompute<T extends Object>(String tid, TransactionsCacheKey capability, T Function() compute) {
    final cached = get<T>(tid, capability);
    if (cached != null) return cached;

    final value = compute();
    set(tid, capability, value);
    return value;
  }

  void invalidate([String? tid]) {
    if (tid != null) {
      _cache.remove(tid);
    } else {
      _cache.clear();
    }
  }
}
