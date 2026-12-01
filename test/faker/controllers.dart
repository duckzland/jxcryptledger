import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/cryptos/model.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/system/settings/states.dart';

import '../support/ux.dart';

final List<CryptosModel> testCryptos = List.unmodifiable([
  CryptosModel(id: 1, name: 'Bitcoin', symbol: 'BTC', status: 1, active: 1),
  CryptosModel(id: 2, name: 'US Dollar', symbol: 'USD', status: 1, active: 1),
  CryptosModel(id: 3, name: 'Euro', symbol: 'EUR', status: 1, active: 1),
  CryptosModel(
    id: 36645,
    name: 'Test source crypto',
    symbol: 'TSC',
    status: 1,
    active: 1,
  ),
  CryptosModel(
    id: 1437,
    name: 'Test reference crypto',
    symbol: 'TRC',
    status: 1,
    active: 1,
  ),
]);

class CryptosControllerFaker extends ChangeNotifier
    implements CryptosController {
  final List<CryptosModel> cryptos;
  final List<CryptosModel>? _fetchResult;
  bool _isFetching = false;
  int fetchCount = 0;
  int symbolMapGenerationCount = 0;

  CryptosControllerFaker({
    Iterable<CryptosModel>? cryptos,
    Iterable<CryptosModel>? fetchResult,
  }) : cryptos = (cryptos ?? testCryptos).toList(),
       _fetchResult = fetchResult?.toList();

  CryptosControllerFaker.empty({Iterable<CryptosModel>? fetchResult})
    : cryptos = [],
      _fetchResult = fetchResult?.toList();

  @override
  bool get hasCryptos => cryptos.isNotEmpty;

  @override
  bool get isFetching => _isFetching;

  @override
  bool isEmpty() => cryptos.isEmpty;

  @override
  bool isNotEmpty() => cryptos.isNotEmpty;

  @override
  CryptosModel? get(String id) =>
      cryptos.where((crypto) => crypto.id.toString() == id).firstOrNull;

  @override
  String? getSymbol(int id) =>
      cryptos.where((crypto) => crypto.id == id).firstOrNull?.symbol;

  @override
  List<CryptosModel> filter(String query) {
    final normalizedQuery = query.toLowerCase();
    return cryptos
        .where((crypto) => crypto.searchKey.contains(normalizedQuery))
        .toList();
  }

  @override
  Future<void> fetch() async {
    fetchCount++;
    _isFetching = true;
    notifyListeners();
    if (_fetchResult != null) {
      cryptos
        ..clear()
        ..addAll(_fetchResult);
    }
    _isFetching = false;
    notifyListeners();
  }

  @override
  void generateSymbolMap() {
    symbolMapGenerationCount++;
  }

  void setCryptos(Iterable<CryptosModel> values) {
    cryptos
      ..clear()
      ..addAll(values);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    reportMissingFakeMethod('CryptosControllerFaker', invocation);
    return super.noSuchMethod(invocation);
  }
}

class RatesControllerFaker extends ChangeNotifier implements RatesController {
  final Map<(int sourceId, int targetId), Decimal> storedRates;
  final List<(int sourceId, int targetId)> queuedPairs = [];
  final List<(int sourceId, int targetId)> deletedPairs = [];
  Decimal? _defaultRate;
  int needRatesUpdateCount = 0;

  RatesControllerFaker({
    Map<(int sourceId, int targetId), Decimal> storedRates = const {},
    Decimal? defaultRate,
  }) : storedRates = Map.of(storedRates),
       _defaultRate = defaultRate;

  int get queueRequests => queuedPairs.length;

  @override
  Decimal getStoredRate(int sourceId, int targetId, {bool throwable = false}) {
    if (sourceId == targetId) {
      return Decimal.one;
    }
    return storedRates[(sourceId, targetId)] ??
        _defaultRate ??
        Decimal.fromInt(-9999);
  }

  @override
  void addQueue(int sourceId, int targetId, {bool force = true}) {
    queuedPairs.add((sourceId, targetId));
  }

  @override
  Future<void> deleteById(int sourceId, int targetId) async {
    deletedPairs.add((sourceId, targetId));
  }

  @override
  void updateNeedRates() {
    needRatesUpdateCount++;
  }

  void storeRate(Decimal value) {
    _defaultRate = value;
    notifyListeners();
  }

  void setStoredRate(int sourceId, int targetId, Decimal value) {
    storedRates[(sourceId, targetId)] = value;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    reportMissingFakeMethod('RatesControllerFaker', invocation);
    return super.noSuchMethod(invocation);
  }
}

class StateControllerFaker implements StateController {
  final Map<String, dynamic> values;

  StateControllerFaker({Map<String, dynamic> initialValues = const {}})
    : values = Map.of(initialValues);

  @override
  dynamic get(String key, {dynamic defaultValue}) =>
      values[key] ?? defaultValue;

  @override
  void set(String key, dynamic value) {
    values[key] = value;
  }

  @override
  void remove(String key) {
    values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    reportMissingFakeMethod('StateControllerFaker', invocation);
    return super.noSuchMethod(invocation);
  }
}
