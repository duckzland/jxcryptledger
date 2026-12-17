import '../../core/decimal.dart';
import '../../core/log.dart';
import 'calculations.dart';
import 'model.dart';

class TransactionsIndex {
  final Map<String, TransactionsModel> Function() _sourceExtractor;

  final _calc = TransactionCalculation();

  Map<String, TransactionsModel>? _byTid;
  Map<String, List<TransactionsModel>>? _byPid;
  Map<String, Map<String, TransactionsModel>>? _byRid;

  final Map<String, CoreDecimal> _compoundCache = {};
  final Map<String, CoreDecimal> _capitalCache = {};

  final Map<String, int> _flagsCache = {};

  TransactionsIndex(this._sourceExtractor);

  bool get isInitialized => _byTid != null;

  Map<String, TransactionsModel> get byTid {
    _ensureInitialized();
    return _byTid!;
  }

  Map<String, List<TransactionsModel>> get byPid {
    _ensureInitialized();
    return _byPid!;
  }

  Map<String, Map<String, TransactionsModel>> get byRid {
    _ensureInitialized();
    return _byRid!;
  }

  void invalidate() {
    _byTid = null;
    _byPid = null;
    _byRid = null;

    _compoundCache.clear();
    _capitalCache.clear();
    _flagsCache.clear();
  }

  void update(TransactionsModel tx) {
    if (!isInitialized) return;

    _byPid![tx.pid]?.removeWhere((item) => item.tid == tx.tid);

    (_byRid![tx.isRoot ? tx.tid : tx.rid] ??= <String, TransactionsModel>{})[tx.tid] = tx;
    (_byPid![tx.pid] ??= <TransactionsModel>[]).add(tx);

    _capitalCache.clear();
    _compoundCache.clear();
    _flagsCache.clear();
  }

  void remove(TransactionsModel tx) {
    removeByTid(tx.tid);
  }

  void removeByTid(String tid) {
    if (!isInitialized) return;

    final tx = _byTid!.remove(tid);
    final ridGroup = _byRid!.remove(tid);
    final pidChildren = _byPid!.remove(tid);

    _capitalCache.clear();
    _compoundCache.clear();
    _flagsCache.clear();

    final toClean = <TransactionsModel>[?tx, ...?ridGroup?.values, ...?pidChildren];

    for (int i = 0; i < toClean.length; i++) {
      final item = toClean[i];
      if (item.tid != tid) {
        _byTid!.remove(item.tid);
        _byPid!.remove(item.tid);
        _byRid!.remove(item.tid);
      }

      final pList = _byPid![item.pid];
      if (pList != null) {
        pList.removeWhere((t) => t.tid == item.tid);
        if (pList.isEmpty) _byPid!.remove(item.pid);
      }

      if (!item.isRoot) {
        final rMap = _byRid![item.rid];
        if (rMap != null) {
          rMap.remove(item.tid);
          if (rMap.isEmpty) _byRid!.remove(item.rid);
        }
      }
    }
  }

  void generate() {
    final source = _sourceExtractor();
    final roots = <String, Map<String, TransactionsModel>>{};
    final children = <String, List<TransactionsModel>>{};

    for (final tx in source.values) {
      (roots[tx.isRoot ? tx.tid : tx.rid] ??= <String, TransactionsModel>{})[tx.tid] = tx;
      (children[tx.pid] ??= <TransactionsModel>[]).add(tx);
    }

    _byTid = source;
    _byPid = children;
    _byRid = roots;

    _capitalCache.clear();
    _compoundCache.clear();
    _flagsCache.clear();

    logln("Generating tx indexes", "INDEXING");
  }

  void _ensureInitialized() {
    if (!isInitialized) {
      generate();
    }
  }

  CoreDecimal getCompoundedGain(TransactionsModel tx) {
    final rootId = tx.isRoot ? tx.tid : tx.rid;
    final branchMap = byRid[rootId] ?? byTid;

    return _compoundCache[tx.tid] ??= _calc.totalCompoundedProfitLoss(tx, txsMap: branchMap);
  }

  CoreDecimal getCapitalUsed(TransactionsModel tx) {
    final rootId = tx.isRoot ? tx.tid : tx.rid;
    final branchMap = byRid[rootId];

    return _capitalCache[tx.tid] ??= _calc.totalCapitalUsed(
      tx,
      txsMap: (branchMap == null || branchMap.isEmpty) ? byTid : branchMap,
      txsByParent: byPid,
    );
  }

  int getFlags(TransactionsModel tx, int Function(TransactionsModel tx) computeMask) {
    return _flagsCache[tx.tid] ??= computeMask(tx);
  }
}
