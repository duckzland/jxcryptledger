import 'package:decimal/decimal.dart';

import '../../core/math.dart';
import 'model.dart';

class TransactionsHelper {
  TransactionsHelper._();

  static List<TransactionsModel> collectAllRoots({
    Map<String, Map<String, TransactionsModel>>? rtxsMap,
    Iterable<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
  }) {
    if (rtxsMap != null) {
      final roots = <TransactionsModel>[];
      for (final entry in rtxsMap.entries) {
        final root = entry.value[entry.key];
        if (root != null && root.isRoot) {
          roots.add(root);
        }
      }
      return roots;
    }

    final values = txsMap?.values ?? txs;
    if (values == null) return const <TransactionsModel>[];

    return values.where((tx) => tx.isRoot).toList();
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
    Decimal rt = Decimal.one;

    while (ctx.isLeaf) {
      final stx = txsMap[ctx.pid];
      if (stx == null) break;

      final Decimal efa = Math.multiply(ctx.srAmount, rt);

      if (ctx.srId == tx.rrId && efa <= tx.balance && (!stx.isRoot || stx.rrId == tx.rrId)) {
        ptx = stx;
      }

      if (stx.isRoot) break;

      if (stx.rrAmount > Decimal.zero) {
        rt = Math.multiply(rt, Math.divide(ctx.srAmount, stx.rrAmount));
      }

      ctx = stx;
    }

    return ptx;
  }

  static void debugPrintTree(
    TransactionsModel tx,
    Map<String, TransactionsModel> txsMap,
    Map<String, List<TransactionsModel>>? ctxMap,
    Map<String, Decimal>? rb,
  ) {
    final rid = tx.isRoot ? tx.tid : tx.rid;
    final root = txsMap[rid] ?? tx;

    final tid = <String>{};
    TransactionsModel? curr = tx;
    while (curr != null) {
      tid.add(curr.tid);
      if (curr.isRoot) break;
      curr = txsMap[curr.pid];
    }

    final buf = StringBuffer()..writeln('=== FAILING PATH DEBUG (failing tid: ${tx.tid}, root: ${root.tid}) ===');

    void walk(TransactionsModel node, String prefix, bool isLast) {
      final connector = node.isRoot ? '' : (isLast ? '└── ' : '├── ');
      final marker = node.tid == tx.tid ? '  <-- FAILING TX' : '';
      final ret = rb?[node.tid] ?? Decimal.zero;

      buf.writeln(
        '$prefix$connector${node.tid} '
        '[${node.srId} -> ${node.rrId}] '
        'sr:${node.srAmount} -> rr:${node.rrAmount} | '
        'bal:${node.balance} | ret:$ret | '
        'status:${node.status} | closable:${node.closable}$marker',
      );

      // Only keep children that lead to failingTx
      final kids = (ctxMap?[node.tid] ?? const <TransactionsModel>[]).where((k) => tid.contains(k.tid)).toList();

      final nextPrefix = node.isRoot ? '' : '$prefix${isLast ? '    ' : '│   '}';
      for (var i = 0; i < kids.length; i++) {
        walk(kids[i], nextPrefix, i == kids.length - 1);
      }
    }

    walk(root, '', true);
    buf.writeln('=== END FAILING PATH DEBUG ===');
    // ignore: avoid_print
    print(buf.toString());
  }
}
