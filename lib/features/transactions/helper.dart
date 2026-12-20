import '../../core/decimal.dart';
import 'model.dart';

class TransactionsHelper {
  TransactionsHelper._();

  static List<TransactionsModel> collectAllRoots({
    Map<String, Map<String, TransactionsModel>>? rtxsMap,
    Iterable<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
  }) {
    if (rtxsMap != null) {
      return [
        for (final rootId in rtxsMap.keys)
          if (rtxsMap[rootId]?[rootId] case final root? when root.isRoot) root,
      ];
    }

    final values = txsMap?.values ?? txs;
    if (values == null) return const <TransactionsModel>[];

    return [
      for (final tx in values)
        if (tx.isRoot) tx,
    ];
  }

  static List<TransactionsModel> collectAllLeaves(
    TransactionsModel ptx, {
    Map<String, List<TransactionsModel>>? ctxsMap,
    Iterable<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
  }) {
    if (ctxsMap == null) {
      final values = txsMap?.values ?? txs;
      if (values == null) return const <TransactionsModel>[];

      ctxsMap = <String, List<TransactionsModel>>{};
      for (final item in values) {
        if (item.pid.isNotEmpty && item.pid != '0') {
          (ctxsMap[item.pid] ??= <TransactionsModel>[]).add(item);
        }
      }
    }

    final dtxs = <TransactionsModel>[];

    void dfs(TransactionsModel tx) {
      final ctx = ctxsMap![tx.tid];
      if (ctx == null || ctx.isEmpty) return;

      for (final child in ctx) {
        dtxs.add(child);
        dfs(child);
      }
    }

    dfs(ptx);
    return dtxs;
  }

  static List<TransactionsModel> collectRootTreeLeaves(
    TransactionsModel ptx, {
    Iterable<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
  }) {
    final val = txsMap?.values ?? txs;
    if (val == null) return const <TransactionsModel>[];

    return val.where((tx) => !tx.isRoot && tx.rid == ptx.tid).toList();
  }

  static List<TransactionsModel> collectTerminalLeaves(
    TransactionsModel ptx, {
    Map<String, List<TransactionsModel>>? ctxsMap,
    Iterable<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
  }) {
    if (ctxsMap == null) {
      final values = txsMap?.values ?? txs;
      if (values == null) return const <TransactionsModel>[];

      ctxsMap = <String, List<TransactionsModel>>{};
      for (final item in values) {
        if (item.pid.isNotEmpty && item.pid != '0') {
          (ctxsMap[item.pid] ??= <TransactionsModel>[]).add(item);
        }
      }
    }

    final dtxs = <TransactionsModel>[];

    void dfs(TransactionsModel tx) {
      final ctx = ctxsMap![tx.tid];
      if (ctx == null || ctx.isEmpty) {
        if (tx.tid != ptx.tid && !tx.isRoot) {
          dtxs.add(tx);
        }
        return;
      }

      for (final child in ctx) {
        dfs(child);
      }
    }

    dfs(ptx);
    return dtxs;
  }

  static List<TransactionsModel> collectAllTerminalLeaves({
    Iterable<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
    Map<String, List<TransactionsModel>>? ctxsMap,
  }) {
    final val = txsMap?.values ?? txs;
    if (val == null) return const <TransactionsModel>[];

    if (ctxsMap == null) {
      final pids = <String>{};
      for (final item in val) {
        if (item.pid.isNotEmpty && item.pid != '0') {
          pids.add(item.pid);
        }
      }
      return [
        for (final tx in val)
          if (!tx.isRoot && !pids.contains(tx.tid)) tx,
      ];
    }

    return [
      for (final tx in val)
        if (!tx.isRoot && (ctxsMap[tx.tid]?.isEmpty ?? true)) tx,
    ];
  }

  static List<TransactionsModel> collectInBetweenLeaves(
    TransactionsModel start,
    TransactionsModel end, {
    Iterable<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
  }) {
    if (txs == null && txsMap == null) return const <TransactionsModel>[];

    txsMap ??= {for (final item in txs!) item.tid: item};

    final atxs = <TransactionsModel>[];
    TransactionsModel? ntx = start;

    while (ntx != null && !ntx.isRoot) {
      if (ntx.pid.isEmpty || ntx.pid == '0') break;
      final ptx = txsMap[ntx.pid];
      if (ptx == null) break;

      atxs.add(ptx);

      if (ptx.tid == end.tid) break;

      ntx = ptx;
    }

    return atxs;
  }

  static List<TransactionsModel> getLeaf(
    TransactionsModel tx, {
    Map<String, List<TransactionsModel>>? ctxsMap,
    Iterable<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
  }) {
    if (ctxsMap != null) {
      return ctxsMap[tx.tid] ?? const <TransactionsModel>[];
    }

    final val = txsMap?.values ?? txs;
    if (val == null) return const <TransactionsModel>[];

    return [
      for (final ntx in val)
        if (ntx.pid == tx.tid) ntx,
    ];
  }

  static TransactionsModel? getCloseTargetParent(
    TransactionsModel tx, {
    List<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
  }) {
    if (tx.isRoot) return null;
    if (txs == null && txsMap == null) return null;

    txsMap ??= {
      for (final item in txs!)
        if (item.rid == tx.rid || item.tid == tx.rid) item.tid: item,
    };

    TransactionsModel? ptx;
    TransactionsModel ctx = tx;
    CoreDecimal rt = CoreDecimal.one;

    while (ctx.isLeaf) {
      final stx = txsMap[ctx.pid];
      if (stx == null) break;

      final CoreDecimal efa = (ctx.srAmount * rt);

      if (ctx.srId == tx.rrId && efa <= tx.balance && (!stx.isRoot || stx.rrId == tx.rrId)) {
        ptx = stx;
      }

      if (stx.isRoot) break;

      if (stx.rrAmount > CoreDecimal.zero) {
        rt = rt * (ctx.srAmount / stx.rrAmount);
      }

      ctx = stx;
    }

    return ptx;
  }

  static void debugPrintTree(
    TransactionsModel tx,
    Map<String, TransactionsModel> txsMap,
    Map<String, List<TransactionsModel>>? ctxMap,
    Map<String, CoreDecimal>? rb, {
    bool fullTree = false,
    bool includeFailingKids = true,
  }) {
    final rid = tx.isRoot ? tx.tid : tx.rid;
    final root = txsMap[rid] ?? tx;

    final ancestorTids = <String>{};
    TransactionsModel? curr = tx;
    while (curr != null) {
      ancestorTids.add(curr.tid);
      if (curr.isRoot) break;
      curr = txsMap[curr.pid];
    }

    final buf = StringBuffer()..writeln('=== FAILING PATH DEBUG (failing tid: ${tx.tid}, root: ${root.tid}) ===');

    void walk(TransactionsModel node, String prefix, bool isLast, bool inFailingSubtree) {
      final isFailing = node.tid == tx.tid;
      final showAllHere = fullTree || (includeFailingKids && (inFailingSubtree || isFailing));

      final connector = node.isRoot ? '' : (isLast ? '└── ' : '├── ');
      final marker = isFailing ? '  <-- FAILING TX' : '';
      final ret = rb?[node.tid] ?? CoreDecimal.zero;

      buf.writeln(
        '$prefix$connector${node.tid} '
        '[${node.srId} -> ${node.rrId}] '
        'sr:${node.srAmount} -> rr:${node.rrAmount} | '
        'bal:${node.balance} | ret:$ret | '
        'status:${node.status} | closable:${node.closable}$marker',
      );

      final allKids = ctxMap?[node.tid] ?? txsMap.values.where((n) => !n.isRoot && n.pid == node.tid).toList();
      final kids = showAllHere ? allKids : allKids.where((k) => ancestorTids.contains(k.tid)).toList();

      final nextPrefix = node.isRoot ? '' : '$prefix${isLast ? '    ' : '│   '}';
      for (var i = 0; i < kids.length; i++) {
        walk(kids[i], nextPrefix, i == kids.length - 1, inFailingSubtree || isFailing);
      }
    }

    walk(root, '', true, false);
    buf.writeln('=== END FAILING PATH DEBUG ===');
    // ignore: avoid_print
    print(buf.toString());
  }
}
