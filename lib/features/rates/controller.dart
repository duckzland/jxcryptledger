import 'dart:async';

import '../../app/exceptions.dart';
import '../../core/abstracts/controller.dart';
import '../../core/decimal.dart';
import '../../core/memoizer.dart';
import '../../ipc/status/op.dart';
import '../../ipc/protocol/event.dart';

import 'mixins/helper.dart';
import 'model.dart';
import 'repository.dart';

enum RatesControllerCacheKey { oldRate, computedRate }

class RatesController extends CoreBaseController<RatesModel, RatesRepository> with RatesMixinsHelper {
  RatesController(super.repo);

  final CoreMemoizer<RatesControllerCacheKey> _cache = CoreMemoizer<RatesControllerCacheKey>();

  late bool isFetching;
  late bool hasRates;

  bool needRates = true;
  bool Function() checkIfNeedRates = () => true;

  @override
  Future<void> init() async {
    super.init();
    isFetching = false;
    hasRates = !repo.isEmpty();
    _snapshotCurrentAsOldRates();
  }

  void _snapshotCurrentAsOldRates() {
    for (final rateModel in repo.extract()) {
      final uuid = rateModel.uuid;
      final rate = _cache.getOrCompute<CoreDecimal>(uuid, RatesControllerCacheKey.computedRate, () => rateModel.rate);
      _cache.set(uuid, RatesControllerCacheKey.oldRate, rate);
    }
  }

  @override
  void broadcasterAction(IpcBroadcastEvent event) {
    super.broadcasterAction(event);

    if (event.action == repo.boxName) {
      for (final rateModel in repo.extract()) {
        final uuid = rateModel.uuid;
        final cachedNew = _cache.get<CoreDecimal>(uuid, RatesControllerCacheKey.computedRate);
        final fresh = rateModel.rate;
        if (cachedNew != null && cachedNew != fresh) {
          _cache.set(uuid, RatesControllerCacheKey.oldRate, cachedNew);
        }
        _cache.set(uuid, RatesControllerCacheKey.computedRate, fresh);
      }

      if (hasRates != !repo.isEmpty()) {
        hasRates = !repo.isEmpty();
        debounceNotify();
      }
    }

    if (event.actionCode == IpcStatusOp.getCode("refreshRates")) {
      if (event.action == "start") {
        // Snapshot right before the fetch overwrites repo
        _snapshotCurrentAsOldRates();

        if (!isFetching) {
          isFetching = true;
          hasRates = !repo.isEmpty();
          debounceNotify();
        }
      }

      if (event.action == "complete") {
        // Refresh computedRate cache now that repo has the new values
        for (final rateModel in repo.extract()) {
          _cache.set(rateModel.uuid, RatesControllerCacheKey.computedRate, rateModel.rate);
        }

        isFetching = false;
        hasRates = !repo.isEmpty();
        debounceNotify();
      }

      return;
    }
  }

  CoreDecimal getStoredRate(int sourceId, int targetId, {bool throwable = false}) {
    if (sourceId == targetId) return CoreDecimal.one;

    if (!isValidPair(sourceId, targetId)) {
      if (!throwable) return CoreDecimal.fromInt(-9999);
      throw NetworkingException(
        AppErrorCode.netInvalidRatePayload,
        'Invalid rate pair: $sourceId -> $targetId',
        "One of the selected cryptocurrencies is not valid.",
      );
    }

    final uuid = "$sourceId-$targetId";
    final existing = repo.get(uuid);
    if (existing == null) return CoreDecimal.fromInt(-9999);

    return _cache.getOrCompute<CoreDecimal>(uuid, RatesControllerCacheKey.computedRate, () => existing.rate);
  }

  CoreDecimal getOldRate(int sourceId, int targetId) {
    if (sourceId == targetId) return CoreDecimal.one;
    final uuid = "$sourceId-$targetId";
    return _cache.get<CoreDecimal>(uuid, RatesControllerCacheKey.oldRate) ?? getStoredRate(sourceId, targetId);
  }

  void addQueue(int sourceId, int targetId, {bool force = true}) {
    if (!isValidPair(sourceId, targetId)) return;
    if (!force && (repo.get("$sourceId-$targetId") != null || repo.get("$targetId-$sourceId") != null)) return;
    ipcClient.send(op: IpcStatusOp.getCode("addRateQueue"), action: "$sourceId-$targetId", key: force);
  }

  Future<void> refreshRates() async {
    await ipcClient.send(op: IpcStatusOp.getCode("refreshRates"), action: "action", key: "refresh_rates");
  }

  Future<void> deleteById(int sourceId, int targetId) async {
    _cache.invalidate("$sourceId-$targetId");
    await repo.delete("$sourceId-$targetId");
  }

  void updateNeedRates() {
    final nr = checkIfNeedRates();
    if (nr != needRates) {
      needRates = nr;
      debounceNotify();
    }
  }
}
