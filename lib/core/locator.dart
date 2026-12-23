class CoreLocator {
  static final CoreLocator getit = CoreLocator._();
  CoreLocator._();

  final Map<Type, Object Function()> _factories = {};
  final Map<Type, Object> _singletons = {};

  void registerLazySingleton<T extends Object>(T Function() factoryFunc) {
    _factories[T] = factoryFunc;
  }

  void registerSingleton<T extends Object>(T instance) {
    _singletons[T] = instance;
  }

  void unregister<T extends Object>() {
    _singletons.remove(T);
    _factories.remove(T);
  }

  T call<T extends Object>() {
    if (_singletons.containsKey(T)) {
      return _singletons[T] as T;
    }
    final factory = _factories[T];
    if (factory == null) {
      throw Exception('Type $T is not registered in CoreLocator');
    }
    final instance = factory() as T;
    _singletons[T] = instance;
    return instance;
  }

  void reset() {
    _singletons.clear();
    _factories.clear();
  }
}
