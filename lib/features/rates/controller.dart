import 'dart:async';

import '../../app/exceptions.dart';
import '../../core/abstracts/controller.dart';
import '../../core/decimal.dart';
import '../../ipc/status/op.dart';
import '../../ipc/protocol/event.dart';

import 'mixins/helper.dart';
import 'model.dart';
import 'repository.dart';

class RatesController extends CoreBaseController<RatesModel, RatesRepository> with RatesMixinsHelper {
  RatesController(super.repo);

  late bool isFetching;
  late bool hasRates;

  bool needRates = true;
  bool Function() checkIfNeedRates = () => true;

  @override
  Future<void> init() async {
    super.init();
    isFetching = false;
    hasRates = !repo.isEmpty();
  }

  @override
  void broadcasterAction(IpcBroadcastEvent event) {
    super.broadcasterAction(event);

    if (event.action == repo.boxName) {
      if (hasRates != !repo.isEmpty()) {
        hasRates = !repo.isEmpty();
        debounceNotify();
      }
    }

    if (event.actionCode == IpcStatusOp.getCode("refreshRates")) {
      if (event.action == "start") {
        if (!isFetching) {
          isFetching = true;
          hasRates = !repo.isEmpty();
          debounceNotify();
        }
      }

      if (event.action == "complete") {
        isFetching = false;
        hasRates = !repo.isEmpty();
        debounceNotify();
      }

      return;
    }
  }

  CoreDecimal getStoredRate(int sourceId, int targetId, {bool throwable = false}) {
    if (sourceId == targetId) {
      return CoreDecimal.one;
    }

    if (!isValidPair(sourceId, targetId)) {
      if (!throwable) {
        return CoreDecimal.fromInt(-9999);
      }

      throw NetworkingException(
        AppErrorCode.netInvalidRatePayload,
        'Invalid rate pair: $sourceId -> $targetId',
        "One of the selected cryptocurrencies is not valid.",
      );
    }

    final existing = repo.get("$sourceId-$targetId");
    return existing?.rate ?? CoreDecimal.fromInt(-9999);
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
