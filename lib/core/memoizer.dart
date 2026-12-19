class CoreMemoizer<K extends Enum> {
  bool shouldCache = true;
  final Map<String, Map<K, Object>> _cache = {};

  CoreMemoizer({this.shouldCache = true});

  bool get isEmpty => _cache.isEmpty;
  int get length => _cache.length;

  T? get<T>(String tid, K key) {
    if (!shouldCache) return null;
    return _cache[tid]?[key] as T?;
  }

  void set(String tid, K key, Object value) {
    if (!shouldCache) return;
    (_cache[tid] ??= {})[key] = value;
  }

  T getOrCompute<T extends Object>(String tid, K key, T Function() compute) {
    if (!shouldCache) return compute();

    final cached = get<T>(tid, key);
    if (cached != null) return cached;

    final value = compute();
    set(tid, key, value);
    return value;
  }

  void invalidate([String? tid]) {
    if (!shouldCache) {
      if (_cache.isNotEmpty) {
        _cache.clear();
      }
      return;
    }
    if (tid != null) {
      _cache.remove(tid);
    } else {
      _cache.clear();
    }
  }
}
