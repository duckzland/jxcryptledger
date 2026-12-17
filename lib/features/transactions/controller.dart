import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../core/abstracts/controller.dart';
import '../../core/decimal.dart';
import '../../core/mixins/controllers/exportable.dart';
import '../../core/mixins/controllers/id_generator.dart';
import '../../core/mixins/controllers/rateable.dart';
import 'batch/action.dart';
import 'batch/ops.dart';
import 'cache.dart';
import 'helper.dart';
import 'model.dart';
import 'repository.dart';

class TransactionsController extends CoreBaseController<TransactionsModel, TransactionsRepository>
    with
        CoreMixinsControllersIdGenerator<TransactionsModel, TransactionsRepository>,
        CoreMixinsControllersExportable<TransactionsModel, TransactionsRepository>,
        CoreMixinsControllersRateable<TransactionsModel, TransactionsRepository> {
  TransactionsController(super.repo);

  final _cache = TransactionsCache();

  @override
  Future<void> init() async {
    await super.init();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      scheduleRates();
    });
  }

  @override
  void onAction(String op, String? uuid) {
    print("Firing onaction $op, $uuid");
    _cache.invalidate();
  }

  Future<void> close(TransactionsModel tx) async {
    await repo.close(tx);
    _cache.invalidate();
    load();
  }

  Future<void> finalize(TransactionsModel tx) async {
    await repo.finalize(tx);
    _cache.invalidate();
    load();
  }

  Future<void> refund(TransactionsModel tx) async {
    await repo.refund(tx);
    _cache.invalidate();
    load();
  }

  Future<TransactionsBatchOps> batchOperation(TransactionsBatchOps ops) async {
    final failedTags = <Object>{};

    for (final action in ops.actions) {
      if (action.tag != null && failedTags.contains(action.tag)) {
        action.error = StateError('Skipped because a previous step in the group failed.');
        continue;
      }

      _cache.invalidate();

      try {
        await switch (action) {
          TransactionsCloseAction(:final tx) => repo.close(tx),
          TransactionsAddAction(:final tx) => repo.add(tx),
          TransactionsRemoveAction(:final tx) => repo.remove(tx),
          TransactionsRefundAction(:final tx) => repo.refund(tx),
          TransactionsFinalizeAction(:final tx) => repo.finalize(tx),
          TransactionsUpdateAction(:final tx) => repo.update(tx),
        };
        action.id = action.tx.tid;
      } catch (e) {
        action.error = e;
        if (action.tag != null) failedTags.add(action.tag!);
      }
    }

    _cache.invalidate();
    load();
    return ops;
  }

  TransactionsModel? getParent(TransactionsModel tx) {
    return repo.getIndexedMap()[tx.pid];
  }

  TransactionsModel? getRoot(TransactionsModel tx) {
    return repo.getIndexedMap()[tx.isRoot ? tx.tid : tx.rid];
  }

  Map<String, TransactionsModel> getIndexedMap() {
    return repo.getIndexedMap();
  }

  Map<String, List<TransactionsModel>> getIndexedParentMap() {
    return repo.getIndexedParentMap();
  }

  Map<String, Map<String, TransactionsModel>> getIndexedRootMap() {
    return repo.getIndexedRootMap();
  }

  CoreDecimal getCompoundedGain(TransactionsModel tx) {
    return _cache.getCompoundedGain(tx, byTid: repo.getIndexedMap(), byRid: repo.getIndexedRootMap());
  }

  CoreDecimal getCapitalUsed(TransactionsModel tx) {
    return _cache.getCapitalUsed(tx, byTid: repo.getIndexedMap(), byPid: repo.getIndexedParentMap(), byRid: repo.getIndexedRootMap());
  }

  bool hasLeaf(TransactionsModel tx) {
    final cached = _cache.get(tx.tid, TransactionsCapability.hasLeaf);
    if (cached != null) return cached;

    final result = TransactionsHelper.getLeaf(tx, ctxsMap: repo.getIndexedParentMap()).isNotEmpty;
    _cache.set(tx.tid, TransactionsCapability.hasLeaf, result);
    return result;
  }

  bool hasTradeableLeaf(TransactionsModel tx) {
    final cached = _cache.get(tx.tid, TransactionsCapability.hasTradeableLeaf);
    if (cached != null) return cached;

    final leaves = TransactionsHelper.collectAllLeaves(tx, ctxsMap: repo.getIndexedParentMap());

    if (leaves.isEmpty) {
      _cache.set(tx.tid, TransactionsCapability.hasTradeableLeaf, false);
      return false;
    }

    for (final ttx in leaves) {
      if (ttx.isActive || ttx.isPartial) {
        _cache.set(tx.tid, TransactionsCapability.hasTradeableLeaf, true);
        return true;
      }
    }

    _cache.set(tx.tid, TransactionsCapability.hasTradeableLeaf, false);
    return false;
  }

  bool hasClosableLeaf() {
    final cached = _cache.get('__global__', TransactionsCapability.hasClosableLeaf);
    if (cached != null) return cached;

    final leaves = TransactionsHelper.collectAllTerminalLeaves(txsMap: repo.getIndexedMap(), ctxsMap: repo.getIndexedParentMap());

    for (final tx in leaves) {
      if (isClosable(tx)) {
        _cache.set('__global__', TransactionsCapability.hasClosableLeaf, true);
        return true;
      }
    }

    _cache.set('__global__', TransactionsCapability.hasClosableLeaf, false);
    return false;
  }

  bool hasFinalizable() {
    final cached = _cache.get('__global__', TransactionsCapability.hasFinalizable);
    if (cached != null) return cached;

    final txs = repo.extract();
    for (final tx in txs) {
      if (isFinalizable(tx)) {
        _cache.set('__global__', TransactionsCapability.hasFinalizable, true);
        return true;
      }
    }

    _cache.set('__global__', TransactionsCapability.hasFinalizable, false);
    return false;
  }

  bool hasDeletableRoot() {
    final cached = _cache.get('__global__', TransactionsCapability.hasDeletableRoot);
    if (cached != null) return cached;

    final roots = TransactionsHelper.collectAllRoots(rtxsMap: repo.getIndexedRootMap());
    for (final tx in roots) {
      if (isDeletable(tx)) {
        _cache.set('__global__', TransactionsCapability.hasDeletableRoot, true);
        return true;
      }
    }

    _cache.set('__global__', TransactionsCapability.hasDeletableRoot, false);
    return false;
  }

  bool isClosable(TransactionsModel tx) {
    final cached = _cache.get(tx.tid, TransactionsCapability.closable);
    if (cached != null) return cached;

    try {
      repo.canClose(tx, silent: true);
      _cache.set(tx.tid, TransactionsCapability.closable, true);
      return true;
    } catch (_) {
      _cache.set(tx.tid, TransactionsCapability.closable, false);
      return false;
    }
  }

  bool isDeletable(TransactionsModel tx) {
    final cached = _cache.get(tx.tid, TransactionsCapability.deletable);
    if (cached != null) return cached;

    try {
      repo.canDelete(tx, silent: true);
      _cache.set(tx.tid, TransactionsCapability.deletable, true);
      return true;
    } catch (_) {
      _cache.set(tx.tid, TransactionsCapability.deletable, false);
      return false;
    }
  }

  bool isUpdatable(TransactionsModel tx) {
    final cached = _cache.get(tx.tid, TransactionsCapability.updatable);
    if (cached != null) return cached;

    try {
      repo.canUpdate(tx, silent: true);
      _cache.set(tx.tid, TransactionsCapability.updatable, true);
      return true;
    } catch (_) {
      _cache.set(tx.tid, TransactionsCapability.updatable, false);
      return false;
    }
  }

  bool isTradable(TransactionsModel tx) {
    final cached = _cache.get(tx.tid, TransactionsCapability.tradable);
    if (cached != null) return cached;

    try {
      repo.canTrade(tx, silent: true);
      _cache.set(tx.tid, TransactionsCapability.tradable, true);
      return true;
    } catch (_) {
      _cache.set(tx.tid, TransactionsCapability.tradable, false);
      return false;
    }
  }

  bool isRefundable(TransactionsModel tx) {
    final cached = _cache.get(tx.tid, TransactionsCapability.refundable);
    if (cached != null) return cached;

    try {
      repo.canRefund(tx, silent: true);
      _cache.set(tx.tid, TransactionsCapability.refundable, true);
      return true;
    } catch (_) {
      _cache.set(tx.tid, TransactionsCapability.refundable, false);
      return false;
    }
  }

  bool isFinalizable(TransactionsModel tx) {
    final cached = _cache.get(tx.tid, TransactionsCapability.finalizable);
    if (cached != null) return cached;

    try {
      repo.canFinalize(tx, silent: true);
      _cache.set(tx.tid, TransactionsCapability.finalizable, true);
      return true;
    } catch (_) {
      _cache.set(tx.tid, TransactionsCapability.finalizable, false);
      return false;
    }
  }

  bool isClosedTerminals(TransactionsModel tx) {
    final cached = _cache.get(tx.tid, TransactionsCapability.closedTerminals);
    if (cached != null) return cached;

    final leaves = TransactionsHelper.collectTerminalLeaves(tx, ctxsMap: repo.getIndexedParentMap());

    for (final ltx in leaves) {
      if (!ltx.isClosed) {
        _cache.set(tx.tid, TransactionsCapability.closedTerminals, false);
        return false;
      }
    }

    _cache.set(tx.tid, TransactionsCapability.closedTerminals, true);
    return true;
  }

  bool isBothEqual(TransactionsModel txA, TransactionsModel txB) {
    if (identical(txA, txB)) return true;
    if (txA.tid != txB.tid ||
        txA.rid != txB.rid ||
        txA.pid != txB.pid ||
        txA.srId != txB.srId ||
        txA.rrId != txB.rrId ||
        txA.srAmount != txB.srAmount ||
        txA.rrAmount != txB.rrAmount ||
        txA.balance != txB.balance ||
        txA.status != txB.status ||
        txA.closable != txB.closable ||
        txA.timestamp != txB.timestamp ||
        !mapEquals(txA.meta, txB.meta)) {
      return false;
    }

    return true;
  }

  bool isBothEqualGroup(List<TransactionsModel> a, List<TransactionsModel> b) {
    if (a.length != b.length) return false;

    for (int i = 0; i < a.length; i++) {
      if (identical(a[i], b[i])) continue;
      if (!isBothEqual(a[i], b[i])) {
        return false;
      }
    }

    return true;
  }

  bool isEqualToItems(List<TransactionsModel> a) {
    return isBothEqualGroup(a, items);
  }

  List<TransactionsModel> collectAllRoots() {
    return TransactionsHelper.collectAllRoots(rtxsMap: repo.getIndexedRootMap());
  }

  Map<int, CoreDecimal> collectBranchActiveAmount(TransactionsModel tx) {
    final txs = TransactionsHelper.collectAllLeaves(tx, ctxsMap: repo.getIndexedParentMap());

    final Map<int, CoreDecimal> branchAmounts = {};

    for (final rtx in txs) {
      if ((rtx.isActive || rtx.isPartial) && rtx.tid != tx.tid) {
        final key = rtx.rrId;
        branchAmounts[key] = (branchAmounts[key] ?? CoreDecimal.zero) + rtx.balance;
      }
    }

    return branchAmounts;
  }

  Map<int, CoreDecimal> collectBranchFinalizedAmount(TransactionsModel tx) {
    final txs = TransactionsHelper.collectAllLeaves(tx, ctxsMap: repo.getIndexedParentMap());

    final Map<int, CoreDecimal> branchAmounts = {};

    for (final rtx in txs) {
      if ((rtx.isFinalized) && rtx.tid != tx.tid) {
        final key = rtx.rrId;
        branchAmounts[key] = (branchAmounts[key] ?? CoreDecimal.zero) + rtx.balance;
      }
    }

    return branchAmounts;
  }

  List<TransactionsModel> collectTradableLeaves(TransactionsModel tx) {
    final leaves = TransactionsHelper.collectAllLeaves(tx, ctxsMap: repo.getIndexedParentMap());

    if (leaves.isEmpty) {
      return [];
    }

    final tradableLeaves = <TransactionsModel>[];
    for (final ttx in leaves) {
      if (ttx.isActive || ttx.isPartial) {
        tradableLeaves.add(ttx);
      }
    }

    return tradableLeaves;
  }

  List<TransactionsModel> collectFinalizedLeaves(TransactionsModel tx) {
    final leaves = TransactionsHelper.collectAllLeaves(tx, ctxsMap: repo.getIndexedParentMap());

    if (leaves.isEmpty) {
      return [];
    }

    final tradableLeaves = <TransactionsModel>[];
    for (final ttx in leaves) {
      if (ttx.isFinalized) {
        tradableLeaves.add(ttx);
      }
    }

    return tradableLeaves;
  }

  List<TransactionsModel> collectBranchWithTarget(TransactionsModel target) {
    final lookup = repo.getIndexedMap();
    final children = repo.getIndexedParentMap();
    final List<TransactionsModel> branch = [];
    TransactionsModel? current = target;

    while (current != null) {
      branch.insert(0, current);
      if (current.isRoot) break;
      current = lookup[current.pid];
    }

    final List<TransactionsModel> descendants = [];
    void collectChildren(TransactionsModel node) {
      for (final tx in children[node.tid] ?? const <TransactionsModel>[]) {
        descendants.add(tx);
        collectChildren(tx);
      }
    }

    collectChildren(target);

    return [...branch, ...descendants];
  }
}
