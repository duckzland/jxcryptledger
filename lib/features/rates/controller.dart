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
    _snapshot();
  }

  void _snapshot() {
    for (final rtx in repo.extract()) {
      _cache.set(
        rtx.uuid,
        RatesControllerCacheKey.oldRate,
        _cache.getOrCompute<CoreDecimal>(rtx.uuid, RatesControllerCacheKey.computedRate, () => rtx.rate),
      );
    }
  }

  @override
  void broadcasterAction(IpcBroadcastEvent event) {
    super.broadcasterAction(event);

    if (event.action == repo.boxName) {
      for (final rtx in repo.extract()) {
        final rto = _cache.get<CoreDecimal>(rtx.uuid, RatesControllerCacheKey.computedRate);
        if (rto != null && rto != rtx.rate) {
          _cache.set(rtx.uuid, RatesControllerCacheKey.oldRate, rto);
        }
        _cache.set(rtx.uuid, RatesControllerCacheKey.computedRate, rtx.rate);
      }

      if (hasRates != !repo.isEmpty()) {
        hasRates = !repo.isEmpty();
        debounceNotify();
      }
    }

    if (event.actionCode == IpcStatusOp.getCode("refreshRates")) {
      if (event.action == "start") {
        _snapshot();

        if (!isFetching) {
          isFetching = true;
          hasRates = !repo.isEmpty();
          debounceNotify();
        }
      }

      if (event.action == "complete") {
        for (final rtx in repo.extract()) {
          _cache.set(rtx.uuid, RatesControllerCacheKey.computedRate, rtx.rate);
        }

        isFetching = false;
        hasRates = !repo.isEmpty();
        debounceNotify();
      }

      return;
    }
  }

  CoreDecimal getRate(int sourceId, int targetId, {bool throwable = false}) {
    if (sourceId == targetId) return CoreDecimal.one;

    if (!isValid(sourceId, targetId)) {
      if (!throwable) return CoreDecimal.fromInt(-9999);
      throw NetworkingException(
        AppErrorCode.netInvalidRatePayload,
        'Invalid rate pair: $sourceId -> $targetId',
        "One of the selected cryptocurrencies is not valid.",
      );
    }

    final uuid = "$sourceId-$targetId";
    final rtx = repo.get(uuid);
    if (rtx == null) return CoreDecimal.fromInt(-9999);

    return _cache.getOrCompute<CoreDecimal>(uuid, RatesControllerCacheKey.computedRate, () => rtx.rate);
  }

  CoreDecimal getOldRate(int sourceId, int targetId) {
    if (sourceId == targetId) return CoreDecimal.one;
    return _cache.get<CoreDecimal>("$sourceId-$targetId", RatesControllerCacheKey.oldRate) ?? getRate(sourceId, targetId);
  }

  void queue(int sourceId, int targetId, {bool force = true}) {
    if (!isValid(sourceId, targetId)) return;
    if (!force && (repo.get("$sourceId-$targetId") != null || repo.get("$targetId-$sourceId") != null)) return;
    ipcClient.send(op: IpcStatusOp.getCode("addRateQueue"), action: "$sourceId-$targetId", key: force);
  }

  Future<void> refresh() async {
    await ipcClient.send(op: IpcStatusOp.getCode("refreshRates"), action: "action", key: "refresh_rates");
  }

  Future<void> deleteById(int sourceId, int targetId) async {
    await repo.delete("$sourceId-$targetId");
    _cache.invalidate("$sourceId-$targetId");
  }

  void updateNeedRates() {
    final nr = checkIfNeedRates();
    if (nr != needRates) {
      needRates = nr;
      debounceNotify();
    }
  }
}
