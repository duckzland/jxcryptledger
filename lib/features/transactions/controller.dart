import 'package:flutter/scheduler.dart';

import '../../core/memoizer.dart';
import '../../core/abstracts/controller.dart';
import '../../core/decimal.dart';
import '../../core/mixins/controllers/exportable.dart';
import '../../core/mixins/controllers/id_generator.dart';
import '../../core/mixins/controllers/rateable.dart';
import 'batch/action.dart';
import 'batch/ops.dart';
import 'calculations.dart';
import 'helper.dart';
import 'model.dart';
import 'repository.dart';

enum TransactionsControllerCacheKey {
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

class TransactionsController extends CoreBaseController<TransactionsModel, TransactionsRepository>
    with
        CoreMixinsControllersIdGenerator<TransactionsModel, TransactionsRepository>,
        CoreMixinsControllersExportable<TransactionsModel, TransactionsRepository>,
        CoreMixinsControllersRateable<TransactionsModel, TransactionsRepository> {
  TransactionsController(super.repo);

  final _cache = CoreMemoizer<TransactionsControllerCacheKey>();
  final _calc = const TransactionCalculation();

  @override
  Future<void> init() async {
    await super.init();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      scheduleRates();
    });
  }

  @override
  void start() {
    super.start();
    _cache.shouldCache = listItems.length >= 5000;
  }

  @override
  void onAction(String op, String? uuid) {
    if (uuid == null) return _cache.invalidate();

    final tx = repo.getIndexedMap()[uuid];
    final rootId = tx == null ? uuid : (tx.isRoot ? tx.tid : tx.rid);
    final branch = repo.getIndexedRootMap()[rootId];

    if (branch == null || branch.length > 10000) {
      return _cache.invalidate();
    }

    branch.keys.forEach(_cache.invalidate);
    _cache.invalidate('__global__');
  }

  Future<void> close(TransactionsModel tx) async {
    await repo.close(tx);
    onAction('close', tx.uuid);
    load();
  }

  Future<void> finalize(TransactionsModel tx) async {
    await repo.finalize(tx);
    onAction('finalize', tx.uuid);
    load();
  }

  Future<void> refund(TransactionsModel tx) async {
    await repo.refund(tx);
    onAction('refund', tx.uuid);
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

  List<TransactionsModel> getRoots(List<TransactionsModel> txs) {
    return _cache.getOrCompute('__global__', TransactionsControllerCacheKey.allRoots, () {
      return TransactionsHelper.collectAllRoots(txs: txs, txsMap: repo.getIndexedMap());
    });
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

  List<TransactionsModel> getTradableLeaves(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.tradableLeaves, () {
      final leaves = TransactionsHelper.collectAllLeaves(tx, ctxsMap: repo.getIndexedParentMap());
      if (leaves.isEmpty) return [];

      final tradableLeaves = <TransactionsModel>[];
      for (final ttx in leaves) {
        if (ttx.isActive || ttx.isPartial) {
          tradableLeaves.add(ttx);
        }
      }

      return tradableLeaves;
    });
  }

  List<TransactionsModel> getFinalizedLeaves(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.finalizedLeaves, () {
      final leaves = TransactionsHelper.collectAllLeaves(tx, ctxsMap: repo.getIndexedParentMap());
      if (leaves.isEmpty) return [];

      final finalizedLeaves = <TransactionsModel>[];
      for (final ttx in leaves) {
        if (ttx.isFinalized) {
          finalizedLeaves.add(ttx);
        }
      }

      return finalizedLeaves;
    });
  }

  List<TransactionsModel> getBranchWithTarget(TransactionsModel target) {
    return _cache.getOrCompute(target.tid, TransactionsControllerCacheKey.branchWithTarget, () {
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
    });
  }

  CoreDecimal getTotalCompoundedGain(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.compoundedGain, () {
      final rootId = tx.isRoot ? tx.tid : tx.rid;
      final branchMap = repo.getIndexedRootMap()[rootId] ?? repo.getIndexedMap();

      return _calc.totalCompoundedProfitLoss(tx, txsMap: branchMap);
    });
  }

  CoreDecimal getTotalCapitalUsed(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.capitalUsed, () {
      final rootId = tx.isRoot ? tx.tid : tx.rid;
      final branchMap = repo.getIndexedRootMap()[rootId];

      return _calc.totalCapitalUsed(
        tx,
        txsMap: (branchMap == null || branchMap.isEmpty) ? repo.getIndexedMap() : branchMap,
        txsByParent: repo.getIndexedParentMap(),
      );
    });
  }

  bool hasLeaf(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.hasLeaf, () {
      return TransactionsHelper.getLeaf(tx, ctxsMap: repo.getIndexedParentMap()).isNotEmpty;
    });
  }

  bool hasTradeableLeaf(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.hasTradeableLeaf, () {
      final leaves = TransactionsHelper.collectAllLeaves(tx, ctxsMap: repo.getIndexedParentMap());

      for (final ttx in leaves) {
        if (ttx.isActive || ttx.isPartial) return true;
      }

      return false;
    });
  }

  bool hasFinalizable() {
    return _cache.getOrCompute('__global__', TransactionsControllerCacheKey.hasFinalizable, () {
      for (final tx in repo.extract()) {
        if (isFinalizable(tx)) return true;
      }
      return false;
    });
  }

  bool hasClosableLeaf() {
    return _cache.getOrCompute('__global__', TransactionsControllerCacheKey.hasClosableLeaf, () {
      final leaves = TransactionsHelper.collectAllTerminalLeaves(txsMap: repo.getIndexedMap(), ctxsMap: repo.getIndexedParentMap());
      for (final tx in leaves) {
        if (isClosable(tx)) return true;
      }
      return false;
    });
  }

  bool hasDeletableRoot() {
    return _cache.getOrCompute('__global__', TransactionsControllerCacheKey.hasDeletableRoot, () {
      final roots = TransactionsHelper.collectAllRoots(rtxsMap: repo.getIndexedRootMap());
      for (final tx in roots) {
        if (isDeletable(tx)) return true;
      }
      return false;
    });
  }

  bool isClosable(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.closable, () {
      try {
        repo.canClose(tx, silent: true);
        final isTerminalLeaf = (repo.getIndexedParentMap()[tx.tid] ?? const []).isEmpty;
        if (isTerminalLeaf) {
          _cache.set('__global__', TransactionsControllerCacheKey.hasClosableLeaf, true);
        }
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  bool isDeletable(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.deletable, () {
      try {
        repo.canDelete(tx, silent: true);
        if (tx.isRoot) {
          _cache.set('__global__', TransactionsControllerCacheKey.hasDeletableRoot, true);
        }
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  bool isUpdatable(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.updatable, () {
      try {
        repo.canUpdate(tx, silent: true);
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  bool isTradable(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.tradable, () {
      try {
        repo.canTrade(tx, silent: true);
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  bool isRefundable(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.refundable, () {
      try {
        repo.canRefund(tx, silent: true);
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  bool isFinalizable(TransactionsModel tx) {
    return _cache.getOrCompute(tx.tid, TransactionsControllerCacheKey.finalizable, () {
      try {
        repo.canFinalize(tx, silent: true);
        _cache.set('__global__', TransactionsControllerCacheKey.hasFinalizable, true);
        return true;
      } catch (_) {
        return false;
      }
    });
  }
}
