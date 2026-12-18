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
  allRoots,
}

class TransactionsCache {
  final Map<String, Map<TransactionsCacheKey, Object>> _cache = {};

  bool get isEmpty => _cache.isEmpty;
  int get length => _cache.length;

  T? get<T>(String tid, TransactionsCacheKey key) {
    return _cache[tid]?[key] as T?;
  }

  void set(String tid, TransactionsCacheKey key, Object value) {
    (_cache[tid] ??= {})[key] = value;
  }

  T getOrCompute<T extends Object>(String tid, TransactionsCacheKey key, T Function() compute) {
    final cached = get<T>(tid, key);
    if (cached != null) return cached;

    final value = compute();
    set(tid, key, value);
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
