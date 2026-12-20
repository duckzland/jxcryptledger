import '../../core/decimal.dart';
import 'helper.dart';
import 'model.dart';

class TransactionCalculation {
  const TransactionCalculation();

  Map<String, CoreDecimal> spreadByWeights(CoreDecimal amount, Iterable<TransactionsModel> txs, Map<String, CoreDecimal> weights) {
    final txList = txs.toList();
    final totalWeight = txList.fold<CoreDecimal>(CoreDecimal.zero, (total, tx) {
      final w = weights[tx.uuid] ?? CoreDecimal.zero;
      return w.sign > 0 ? total + w : total;
    });

    if (totalWeight.sign <= 0) {
      return {for (final tx in txList) tx.uuid: CoreDecimal.zero};
    }

    final lastPositive = txList.lastIndexWhere((tx) => (weights[tx.uuid] ?? CoreDecimal.zero).sign > 0);

    final allocations = <String, CoreDecimal>{};
    var allocated = CoreDecimal.zero;
    final unitAmount = amount / totalWeight;

    for (var index = 0; index < txList.length; index++) {
      final tx = txList[index];
      final weight = weights[tx.uuid] ?? CoreDecimal.zero;
      if (weight.sign <= 0) {
        allocations[tx.uuid] = CoreDecimal.zero;
        continue;
      }

      final allocation = index == lastPositive ? amount - allocated : unitAmount * weight;
      allocations[tx.uuid] = allocation;
      allocated += allocation;
    }

    return allocations;
  }

  Map<String, CoreDecimal> spreadAmount(CoreDecimal amount, Iterable<TransactionsModel> txs) {
    final txList = txs.toList();
    return spreadByWeights(amount, txList, {for (final tx in txList) tx.uuid: tx.balance});
  }

  CoreDecimal averageExchangedRate(List<TransactionsModel> txs, {bool reverse = false}) {
    var tr = CoreDecimal.zero;
    var count = 0;

    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.rrAmount.sign <= 0) continue;

      final rate = reverse ? tx.reverseRate : tx.rate;
      if (rate.sign != 0) {
        tr += rate;
      }
      count++;
    }

    if (count == 0 || tr.sign == 0) return CoreDecimal.zero;

    return tr.divide(CoreDecimal.fromInt(count));
  }

  CoreDecimal totalSourceBalance(List<TransactionsModel> txs, {bool shrinkPartial = false}) {
    var sum = CoreDecimal.zero;
    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (shrinkPartial && tx.isPartial) {
        if (tx.rrAmount.sign != 0) {
          sum += (tx.balance / tx.rrAmount) * tx.srAmount;
        }
      } else {
        sum += tx.srAmount;
      }
    }
    return sum;
  }

  CoreDecimal totalActiveSourceBalance(List<TransactionsModel> txs) {
    var sum = CoreDecimal.zero;
    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isActive || tx.isPartial) sum += tx.srAmount;
    }
    return sum;
  }

  CoreDecimal totalAquiredAmount(List<TransactionsModel> txs) {
    var sum = CoreDecimal.zero;
    for (var i = 0; i < txs.length; i++) {
      sum += txs[i].rrAmount;
    }
    return sum;
  }

  CoreDecimal totalBalance(List<TransactionsModel> txs) {
    var sum = CoreDecimal.zero;
    for (var i = 0; i < txs.length; i++) {
      sum += txs[i].balance;
    }
    return sum;
  }

  CoreDecimal totalActiveBalance(List<TransactionsModel> txs) {
    var sum = CoreDecimal.zero;
    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isActive || tx.isPartial) sum += tx.balance;
    }
    return sum;
  }

  CoreDecimal totalFinalizedBalance(List<TransactionsModel> txs) {
    var sum = CoreDecimal.zero;
    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isFinalized) sum += tx.balance;
    }
    return sum;
  }

  CoreDecimal totalCapitalAmount(List<TransactionsModel> txs) {
    var sum = CoreDecimal.zero;
    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isCapital) sum += tx.srAmount;
    }
    return sum;
  }

  CoreDecimal totalProfitLoss(List<TransactionsModel> txs, CoreDecimal currentRate, {bool reverse = false, bool shrinkPartial = false}) {
    if (!reverse && currentRate.sign <= 0) return CoreDecimal.zero;

    var fl = CoreDecimal.zero;
    var ubs = CoreDecimal.zero;
    var trs = CoreDecimal.zero;

    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isClosed || tx.balance.sign == 0) continue;

      final bal = tx.balance;
      final sr = (shrinkPartial && tx.isPartial && tx.rrAmount.sign != 0) ? (bal / tx.rrAmount) * tx.srAmount : tx.srAmount;

      trs += sr;

      if (tx.isFinalized) {
        fl += bal;
      } else {
        ubs += bal;
      }
    }

    final convertedUbs = ubs.sign == 0 ? CoreDecimal.zero : (reverse ? ubs * currentRate : ubs / currentRate);
    return (fl + convertedUbs) - trs;
  }

  CoreDecimal totalProfit(List<TransactionsModel> txs, CoreDecimal currentRate, {bool reverse = false, bool shrinkPartial = false}) {
    if (!reverse && currentRate.sign <= 0) return CoreDecimal.zero;

    var flProfit = CoreDecimal.zero;
    var ubsProfit = CoreDecimal.zero;
    var ursProfit = CoreDecimal.zero;

    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isClosed || tx.balance.sign == 0) continue;

      final bal = tx.balance;
      final sr = (shrinkPartial && tx.isPartial && tx.rrAmount.sign != 0) ? (bal / tx.rrAmount) * tx.srAmount : tx.srAmount;

      if (tx.isFinalized) {
        if (bal > sr) flProfit += bal - sr;
        continue;
      }

      if (reverse) {
        if (bal * currentRate > sr) {
          ubsProfit += bal;
          ursProfit += sr;
        }
        continue;
      }

      if (bal > sr * currentRate) {
        ubsProfit += bal;
        ursProfit += sr;
      }
    }

    if (ubsProfit.sign == 0 && ursProfit.sign == 0) {
      return flProfit.sign <= 0 ? CoreDecimal.zero : flProfit;
    }

    final convertedProfit = (reverse ? ubsProfit * currentRate : ubsProfit / currentRate) - ursProfit;
    final total = flProfit + convertedProfit;
    return total.sign <= 0 ? CoreDecimal.zero : total;
  }

  CoreDecimal totalLoss(List<TransactionsModel> txs, CoreDecimal currentRate, {bool reverse = false, bool shrinkPartial = false}) {
    if (!reverse && currentRate.sign <= 0) return CoreDecimal.zero;

    var fl = CoreDecimal.zero;
    var ubs = CoreDecimal.zero;
    var urs = CoreDecimal.zero;

    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isClosed || tx.balance.sign == 0) continue;

      final bal = tx.balance;
      final sr = (shrinkPartial && tx.isPartial && tx.rrAmount.sign != 0) ? (bal / tx.rrAmount) * tx.srAmount : tx.srAmount;

      if (tx.isFinalized) {
        if (bal < sr) fl += bal - sr;
        continue;
      }

      if (reverse) {
        if (bal * currentRate < sr) {
          ubs += bal;
          urs += sr;
        }
        continue;
      }

      if (bal < sr * currentRate) {
        ubs += bal;
        urs += sr;
      }
    }

    if (ubs.sign == 0 && urs.sign == 0) return fl;
    return fl + ((reverse ? ubs * currentRate : ubs / currentRate) - urs);
  }

  CoreDecimal profitLossPercentage(
    List<TransactionsModel> txs,
    CoreDecimal currentRate, {
    bool reverse = false,
    bool shrinkPartial = false,
  }) {
    if (txs.isEmpty) return CoreDecimal.zero;

    final totalBalance = totalSourceBalance(txs, shrinkPartial: shrinkPartial);
    if (totalBalance.sign == 0) return CoreDecimal.zero;

    final totalPL = totalProfitLoss(txs, currentRate, reverse: reverse, shrinkPartial: shrinkPartial);

    return (totalPL / totalBalance) * CoreDecimal.fromInt(100);
  }

  CoreDecimal totalCapitalUsed(
    TransactionsModel tx, {
    List<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
    Map<String, List<TransactionsModel>>? txsByParent,
  }) {
    if (txs == null && txsMap == null) return CoreDecimal.zero;
    txsMap ??= {for (final ntx in txs!) ntx.tid: ntx};

    if (tx.isRoot) {
      final children = TransactionsHelper.getLeaf(tx, ctxsMap: txsByParent, txsMap: txsMap);
      var sum = CoreDecimal.zero;
      for (var i = 0; i < children.length; i++) {
        final ntx = children[i];
        if (ntx.tid != tx.tid) {
          sum += totalCapitalUsed(ntx, txsMap: txsMap, txsByParent: txsByParent);
        }
      }
      return sum;
    }

    final root = txsMap[tx.rid];
    if (root == null || !root.isRoot || root.rrAmount.sign <= 0) return CoreDecimal.zero;

    final atxs = TransactionsHelper.collectInBetweenLeaves(tx, root, txsMap: txsMap);
    if (atxs.isEmpty || atxs.last.tid != root.tid) return CoreDecimal.zero;

    final ctxs = <TransactionsModel>[for (var i = atxs.length - 2; i >= 0; i--) atxs[i], tx];

    final ftx = ctxs.first;
    final ftp = txsMap[ftx.pid];
    if (ftp == null || ftp.tid != root.tid || ftp.rrId != ftx.srId) return CoreDecimal.zero;

    var bc = (root.srAmount * ftx.srAmount) / root.rrAmount;
    var tc = ftx.srAmount;
    var op = ftx.rrId == root.rrId ? tc : (ftx.rrId == root.srId ? bc : ftx.rrAmount);

    for (var i = 1; i < ctxs.length; i++) {
      final ntx = ctxs[i];
      final ptx = txsMap[ntx.pid];
      if (ptx == null || ptx.rrId != ntx.srId || ptx.balance >= ptx.rrAmount || ptx.rrAmount.sign <= 0 || op.sign <= 0) {
        return CoreDecimal.zero;
      }

      final impliedProfit = ptx.rrAmount - op;
      var pf = ptx.profitAmount > impliedProfit ? ptx.profitAmount : impliedProfit;
      var cs = ntx.srAmount;

      final stxs = TransactionsHelper.getLeaf(ptx, ctxsMap: txsByParent, txsMap: txsMap);
      for (var j = 0; j < stxs.length; j++) {
        final stx = stxs[j];
        if (stx.tid == ptx.tid || stx.srId != ptx.rrId) continue;
        if (stx.tid == ntx.tid) {
          if (pf.sign > 0) {
            if (cs <= pf) return CoreDecimal.zero;
            cs -= pf;
          }
          break;
        }
        if (pf.sign > 0) {
          pf = stx.srAmount >= pf ? CoreDecimal.zero : pf - stx.srAmount;
        }
      }

      if (cs > op) cs = op;
      bc = (bc * cs) / op;
      tc = (tc * cs) / op;
      op = ntx.rrId == root.rrId
          ? tc
          : (ntx.rrId == root.srId ? bc : (ntx.srAmount.sign == 0 ? CoreDecimal.zero : (ntx.rrAmount * cs) / ntx.srAmount));
    }

    return bc;
  }

  CoreDecimal totalCompoundedProfitLoss(TransactionsModel tx, {List<TransactionsModel>? txs, Map<String, TransactionsModel>? txsMap}) {
    if (!(tx.isActive || tx.isPartial || tx.isFinalized)) return CoreDecimal.zero;

    if (txs == null && txsMap == null) return tx.profitAmount;
    txsMap ??= {for (final item in txs!) item.tid: item};

    final ptx = TransactionsHelper.getCloseTargetParent(tx, txsMap: txsMap);
    if (ptx == null) return tx.profitAmount;

    final atxs = TransactionsHelper.collectInBetweenLeaves(tx, ptx, txsMap: txsMap);
    if (atxs.isEmpty || atxs.last.tid != ptx.tid) return CoreDecimal.zero;

    var rt = CoreDecimal.one;
    var ctx = tx;

    for (var i = 0; i < atxs.length; i++) {
      final stx = atxs[i];
      if (stx.isRoot) {
        if (stx.rrId == tx.rrId && ctx.srId == tx.rrId) {
          return tx.balance - (ctx.srAmount * rt);
        }
        break;
      }

      if (stx.rrAmount.sign > 0) {
        rt *= ctx.srAmount / stx.rrAmount;
      }

      if (ptx.isLeaf && stx.tid == ptx.tid) {
        return tx.balance - (stx.rrAmount * rt);
      }

      ctx = stx;
    }

    return CoreDecimal.zero;
  }

  Map<String, CoreDecimal> totalReturnedBalances(
    List<TransactionsModel> txs, {
    Map<String, TransactionsModel>? txsMap,
    Map<String, List<TransactionsModel>>? ctxsMap,
  }) {
    txsMap ??= {for (final tx in txs) tx.tid: tx};

    if (ctxsMap == null) {
      ctxsMap = <String, List<TransactionsModel>>{};
      for (final tx in txs) {
        if (tx.isLeaf) {
          (ctxsMap[tx.pid] ??= <TransactionsModel>[]).add(tx);
        }
      }
    }

    final dc = <String, int>{};
    int depthOf(TransactionsModel tx) {
      final root = txsMap![tx.rid];
      if (root == null || tx.isRoot) return 0;
      return dc[tx.tid] ??= TransactionsHelper.collectInBetweenLeaves(tx, root, txsMap: txsMap).length;
    }

    final otxs = [...txs]..sort((a, b) => depthOf(b).compareTo(depthOf(a)));
    final out = <String, CoreDecimal>{};

    for (final tx in otxs) {
      if (!tx.isClosed) continue;

      final rt = (tx.rrAmount + (out[tx.tid] ?? CoreDecimal.zero)) - totalSourceBalance(TransactionsHelper.getLeaf(tx, ctxsMap: ctxsMap));

      if (rt.sign > 0) {
        final root = txsMap[tx.rid];
        final atxs = root != null ? TransactionsHelper.collectInBetweenLeaves(tx, root, txsMap: txsMap) : const <TransactionsModel>[];

        final ntxs = atxs.where((p) => p.rrId == tx.rrId).toList();
        if (ntxs.isNotEmpty) {
          var rem = rt;
          for (final ntx in ntxs) {
            if (rem.sign <= 0) break;
            final cto = totalSourceBalance(TransactionsHelper.getLeaf(ntx, ctxsMap: ctxsMap)) + ntx.balance;
            final cci = ntx.rrAmount + (out[ntx.tid] ?? CoreDecimal.zero);
            final def = cto - cci;

            if (def.sign > 0) {
              final alloc = rem < def ? rem : def;
              out[ntx.tid] = (out[ntx.tid] ?? CoreDecimal.zero) + alloc;
              rem -= alloc;
            }
          }
          if (rem.sign > 0) {
            final ftx = ntxs.last;
            out[ftx.tid] = (out[ftx.tid] ?? CoreDecimal.zero) + rem;
          }
        }
      }
    }

    return out;
  }
}
