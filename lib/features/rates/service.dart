import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../app/exceptions.dart';
import '../../core/abstracts/service.dart';
import '../../core/worker/job.dart';
import '../../core/worker/processor.dart';
import '../../core/log.dart';
import '../../ipc/status/op.dart';
import '../../system/settings/keys.dart';
import '../../system/settings/repository.dart';

import 'mixins/helper.dart';
import 'parsers/result.dart';
import 'parsers/v3.dart';
import 'parsers/pro_v2.dart';

import 'model.dart';
import 'repository.dart';

class RatesService extends CoreBaseService<RatesModel, RatesRepository> with RatesMixinsHelper {
  final SettingsRepository settingsRepo;
  final CoreWorkerProcessor worker = CoreWorkerProcessor();

  RatesService(super.repo, this.settingsRepo);

  bool get isFetching => worker.isFetching;
  bool get isPaused => worker.isPaused;
  bool get hasRates => !repo.isEmpty();

  final List<(int sourceId, int targetId)> _queue = [];
  List<(int sourceId, int targetId)> _inProcessQueue = [];
  Timer? _debounce;

  late String endpoint;
  late String authKey;
  late bool isCustom;
  late bool isLegacy;
  late bool isFreePlan;
  late bool needAuth;

  @override
  Future<void> init() async {
    await repo.init();
    _detectSettings();
  }

  @override
  Future<void> dispose() async {
    _debounce?.cancel();
    worker.dispose();
    await super.dispose();
  }

  void _detectSettings() {
    endpoint = settingsRepo.getByKey<String>(SettingKey.exchangeEndpoint) ?? SettingKey.exchangeEndpoint.defaultValue;
    authKey = settingsRepo.getByKey<String>(SettingKey.authorizationKey) ?? "";

    isFreePlan = endpoint.contains("https://pro-api.coinmarketcap.com/public-api");
    isCustom = !endpoint.contains("coinmarketcap.com");
    isLegacy = endpoint.contains('v2');
    needAuth = isCustom || endpoint.contains("https://pro-api.coinmarketcap.com/v");
  }

  Future<void> cleanupOldRates({Duration olderThan = const Duration(days: 1)}) async {
    final nowEpoch = DateTime.now().microsecondsSinceEpoch;
    final keysToDelete = <dynamic>[];

    for (int i = 0; i < repo.box.length; i++) {
      final rate = repo.box.getAt(i);
      if (rate != null) {
        final ageMs = nowEpoch - rate.timestamp;
        if (ageMs > olderThan.inMilliseconds) {
          keysToDelete.add(repo.box.keyAt(i));
        }
      }
    }

    for (final key in keysToDelete) {
      await repo.box.delete(key);
    }
  }

  Future<void> deleteById(int sourceId, int targetId) async {
    // logln("Deleting $sourceId-$targetId.", "RATES");
    await repo.delete("$sourceId-$targetId");
  }

  Decimal getStoredRate(int sourceId, int targetId, {bool throwable = false}) {
    // Source and target is the same coin the rate is always 1
    if (sourceId == targetId) {
      return Decimal.one;
    }

    if (!throwable) {
      if (!isValidPair(sourceId, targetId)) return Decimal.fromInt(-9999);
    } else {
      validateIds(sourceId, targetId);
    }

    final existing = repo.get("$sourceId-$targetId");
    return existing?.rate ?? Decimal.fromInt(-9999);
  }

  void addQueue(int sourceId, int targetId, {bool force = false}) {
    if (!isValidPair(sourceId, targetId)) return;
    if (!force && (repo.get("$sourceId-$targetId") != null || repo.get("$targetId-$sourceId") != null)) return;

    if (_queue.contains((sourceId, targetId)) || _inProcessQueue.contains((sourceId, targetId))) return;
    if (_queue.contains((targetId, sourceId)) || _inProcessQueue.contains((targetId, sourceId))) return;

    logln("Adding to queue $sourceId - $targetId", "RATES");
    _queue.add((sourceId, targetId));

    _debounce?.cancel();
    _debounce = Timer(Duration(milliseconds: 300), () => _processQueue(force));
  }

  Future<void> refreshRates() async {
    if (cryptosRepo.isEmpty()) {
      logln("No cryptos available, skipping refresh.", "RATES");
      return;
    }

    final all = repo.extract();
    for (final r in all) {
      if (r.sourceId != 0 && r.targetId != 0) {
        addQueue(r.sourceId, r.targetId);
      }
    }

    await _processQueue(false);
  }

  Map<int, Set<int>> _groupJobs(List<(int, int)> jobs) {
    final grouped = <int, Set<int>>{};
    final wb = <int, int>{};
    final seen = <(int, int)>{};
    final cleaned = <(int, int)>[];

    for (final j in jobs) {
      final a = j.$1;
      final b = j.$2;

      final reversed = (b, a);

      if (!isValidPair(a, b)) {
        continue;
      }

      if (seen.contains(reversed)) {
        continue;
      }

      seen.add(j);
      cleaned.add(j);
    }

    for (final (sourceId, targetId) in cleaned) {
      wb[sourceId] = (wb[sourceId] ?? 0) + 1;
      wb[targetId] = (wb[targetId] ?? 0) + 1;
    }

    for (final (rawSource, rawTarget) in cleaned) {
      var sourceId = rawSource;
      var targetId = rawTarget;

      if ((wb[targetId] ?? 0) >= (wb[sourceId] ?? 0)) {
        final tmp = sourceId;
        sourceId = targetId;
        targetId = tmp;
        wb[sourceId] = (wb[sourceId] ?? 0) - 1;
        wb[targetId] = (wb[targetId] ?? 0) + 1;
      }

      grouped.putIfAbsent(sourceId, () => <int>{});
      grouped[sourceId]!.add(targetId);
    }

    for (final sid in grouped.keys.toList()) {
      final uniq = grouped[sid]!.toList();

      if (uniq.length == 1) {
        final nv = uniq.first;
        if (grouped[nv] != null) {
          grouped[nv]!.add(sid);
          grouped.remove(sid);
        }
      }
    }

    return grouped;
  }

  Future<void> _processQueue(bool force) async {
    if (isFetching && !force) return;
    if (isPaused) return;
    if (_queue.isEmpty) return;

    if (!force) {
      worker.isFetching = true;
    }
    _detectSettings();

    broadcasterEmit(IpcStatusOp.getCode("refreshRates"), 'start', '', Uint8List(0));

    final maxPayload = isFreePlan ? 1 : (isCustom ? 40 : 1);
    final collected = <RatesModel>[];

    try {
      final jobs = List<(int, int)>.from(_queue);
      _inProcessQueue = List<(int, int)>.from(_queue);
      _queue.clear();

      final grouped = _groupJobs(jobs);
      List<MapEntry<int, List<int>>> jobQueue;

      if (!isLegacy) {
        jobQueue = grouped.entries.map((e) => MapEntry(e.key, e.value.toList())).toList();
      } else {
        jobQueue = grouped.entries.expand((e) {
          final tids = e.value.toList();
          final chunks = <MapEntry<int, List<int>>>[];

          for (var i = 0; i < tids.length; i += maxPayload) {
            final slice = tids.sublist(i, (i + maxPayload > tids.length) ? tids.length : i + maxPayload);
            chunks.add(MapEntry(e.key, slice));
          }

          return chunks;
        }).toList();
      }

      final workerJobs = jobQueue
          .map(
            (entry) => CoreWorkerJob(
              id: entry.key,
              payload: entry.value,
              callback: (sourceId, targetIds, {fetcher}) => _fetchInternal(sourceId, targetIds, collected: collected, fetcher: fetcher),
              isFreePlan: isFreePlan,
            ),
          )
          .toList();

      if (force) {
        final tempWorker = CoreWorkerProcessor();
        await tempWorker.run(workerJobs);
        tempWorker.dispose();
      } else {
        await worker.run(workerJobs);
      }
    } finally {
      if (collected.isNotEmpty) {
        logln("Saving ${collected.length} fetched rates in single batch", "RATES");
        await repo.addAll(collected);
      }

      _inProcessQueue.clear();

      if (!force) {
        worker.isFetching = false;
      }

      logln("Process queue completed", "RATES");

      broadcasterEmit(IpcStatusOp.getCode("refreshRates"), 'complete', '', Uint8List(0));
    }
  }

  Future<void> _fetchInternal(int sourceId, List<int> targetIds, {required List<RatesModel> collected, http.Client? fetcher}) async {
    if (validCryptoIds.isEmpty) {
      throw NetworkingException(
        AppErrorCode.netMissingCryptos,
        "Rates fetch failed: No cryptos map",
        "Unable to retrieve rates from the server.",
      );
    }
    if (sourceId <= 0) {
      throw NetworkingException(
        AppErrorCode.netInvalidRatePayload,
        "Rates fetch failed: Missing sourceId",
        "Unable to retrieve rates from the server.",
      );
    }

    final validTargets = targetIds.where(validCryptoIds.contains).toList();

    if (!validCryptoIds.contains(sourceId) || validTargets.isEmpty) {
      throw NetworkingException(
        AppErrorCode.netInvalidRatePayload,
        "Rates fetch failed: Invalid id for source and/or target",
        "Unable to retrieve rates from the server.",
      );
    }

    final headers = <String, String>{};
    if (authKey.isNotEmpty && needAuth) {
      if (!isCustom) {
        headers['X-CMC_PRO_API_KEY'] = authKey;
      } else {
        headers['Authorization'] = authKey;
      }
    }

    final uri = Uri.parse(endpoint)
        .replace(queryParameters: {'amount': '1', 'id': sourceId.toString(), 'convert_id': validTargets.join(',')});

    final client = fetcher ?? http.Client();
    final http.Response resp;

    try {
      resp = await client.get(uri, headers: headers);
    } finally {
      if (fetcher == null) {
        client.close();
      }
    }

    // logln("Fetching from : $uri [${resp.statusCode}]", "RATES");

    if (resp.statusCode != 200) {
      throw NetworkingException(
        AppErrorCode.netHttpFailure,
        "Rates fetch failed: HTTP ${resp.statusCode}",
        "Unable to retrieve rates from the server.",
        details: resp.statusCode,
      );
    }

    RatesParserResult parsed;

    try {
      parsed = isLegacy ? parseRatesJsonV2(resp.body) : await compute(parseRatesJsonV3, resp.body);
    } catch (e) {
      throw NetworkingException(
        AppErrorCode.netParseFailure,
        "Rates fetch failed: failed to parse with error: $e",
        "The server returned invalid rates data.",
        details: e,
      );
    }

    final payload = <RatesModel>[];
    for (final rate in parsed.rates) {
      if (validCryptoIds.contains(rate.sourceId) && validCryptoIds.contains(rate.targetId)) {
        payload.add(rate);
      }
    }

    if (payload.isNotEmpty) {
      logln("Adding all rates for $sourceId (${targetIds.length}) -> ${payload.length}/${parsed.rates.length}", "RATES");
      collected.addAll(payload);
    }
  }
}
