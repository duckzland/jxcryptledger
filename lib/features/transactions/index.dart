import 'dart:collection';

import '../../core/log.dart';
import 'model.dart';

class TransactionsIndex {
  final Map<String, TransactionsModel> Function() _sourceExtractor;

  Map<String, TransactionsModel>? _byTid;
  Map<String, List<TransactionsModel>>? _byPid;
  Map<String, Map<String, TransactionsModel>>? _byRid;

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
  }

  void update(TransactionsModel tx) {
    if (!isInitialized) return;

    _byTid![tx.tid] = tx;

    _byPid![tx.pid]?.removeWhere((item) => item.tid == tx.tid);

    (_byRid![tx.isRoot ? tx.tid : tx.rid] ??= <String, TransactionsModel>{})[tx.tid] = tx;
    (_byPid![tx.pid] ??= <TransactionsModel>[]).add(tx);
  }

  void remove(TransactionsModel tx) {
    removeByTid(tx.tid);
  }

  void removeByTid(String tid) {
    if (!isInitialized) return;

    final tx = _byTid!.remove(tid);
    final ridGroup = _byRid!.remove(tid);
    final pidChildren = _byPid!.remove(tid);

    final toClean = <TransactionsModel>[?tx, ...?ridGroup?.values, ...?pidChildren];

    for (int i = 0; i < toClean.length; i++) {
      final item = toClean[i];
      if (item.tid != tid) {
        _byTid!.remove(item.tid);
        _byRid!.remove(item.tid);

        final ntx = _byPid!.remove(item.tid);
        if (ntx != null) {
          toClean.addAll(ntx);
        }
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

    _byTid = Map<String, TransactionsModel>.of(source);
    _byPid = children;
    _byRid = roots;

    logln("Generating tx indexes", "INDEXING");
  }

  void _ensureInitialized() {
    if (!isInitialized) {
      generate();
    }
  }
}
