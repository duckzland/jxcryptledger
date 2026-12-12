import 'package:decimal/decimal.dart';

import '../../core/math.dart';
import 'helper.dart';
import 'model.dart';

class TransactionCalculation {
  const TransactionCalculation();

  Map<String, Decimal> spreadByWeights(Decimal amount, Iterable<TransactionsModel> txs, Map<String, Decimal> weights) {
    final txList = txs.toList();
    final totalWeight = txList.fold<Decimal>(Decimal.zero, (total, tx) {
      final w = weights[tx.uuid] ?? Decimal.zero;
      return w > Decimal.zero ? Math.add(total, w) : total;
    });

    if (totalWeight <= Decimal.zero) {
      return {for (final tx in txList) tx.uuid: Decimal.zero};
    }

    final lastPositive = txList.lastIndexWhere((tx) => (weights[tx.uuid] ?? Decimal.zero) > Decimal.zero);

    final allocations = <String, Decimal>{};
    var allocated = Decimal.zero;
    final unitAmount = Math.divide(amount, totalWeight);

    for (var index = 0; index < txList.length; index++) {
      final tx = txList[index];
      final weight = weights[tx.uuid] ?? Decimal.zero;
      if (weight <= Decimal.zero) {
        allocations[tx.uuid] = Decimal.zero;
        continue;
      }

      final allocation = index == lastPositive ? Math.subtract(amount, allocated) : Math.multiply(unitAmount, weight);
      allocations[tx.uuid] = allocation;
      allocated = Math.add(allocated, allocation);
    }

    return allocations;
  }

  Map<String, Decimal> spreadAmount(Decimal amount, Iterable<TransactionsModel> txs) {
    final txList = txs.toList();
    return spreadByWeights(amount, txList, {for (final tx in txList) tx.uuid: tx.balance});
  }

  Decimal averageExchangedRate(List<TransactionsModel> txs, {bool reverse = false}) {
    Decimal tr = Decimal.zero;
    int count = 0;

    for (int i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.rrAmount <= Decimal.zero) continue;

      final rate = reverse ? tx.reverseRate : tx.rate;
      if (rate != Decimal.zero) {
        tr = Math.add(tr, rate);
      }
      count++;
    }

    return count > 0 ? Math.divide(tr, count.toDecimal()) : Decimal.zero;
  }

  Decimal totalSourceBalance(List<TransactionsModel> txs, {bool shrinkPartial = false}) {
    return txs.fold<Decimal>(Decimal.zero, (sum, tx) {
      Decimal srAmount = tx.srAmount;

      if (shrinkPartial && tx.isPartial) {
        srAmount = Math.multiply(Math.divide(tx.balance, tx.rrAmount), tx.srAmount);
      }

      return Math.add(sum, srAmount);
    });
  }

  Decimal totalActiveSourceBalance(List<TransactionsModel> txs) {
    return txs.fold<Decimal>(Decimal.zero, (sum, tx) => Math.add(sum, (tx.isActive || tx.isPartial) ? tx.srAmount : Decimal.zero));
  }

  Decimal totalBalance(List<TransactionsModel> txs) {
    return txs.fold<Decimal>(Decimal.zero, (sum, tx) => Math.add(sum, tx.balance));
  }

  Decimal totalActiveBalance(List<TransactionsModel> txs) {
    return txs.fold<Decimal>(Decimal.zero, (sum, tx) => Math.add(sum, (tx.isActive || tx.isPartial) ? tx.balance : Decimal.zero));
  }

  Decimal totalFinalizedBalance(List<TransactionsModel> txs) {
    return txs.fold<Decimal>(Decimal.zero, (sum, tx) => Math.add(sum, (tx.isFinalized) ? tx.balance : Decimal.zero));
  }

  Decimal totalCapitalAmount(List<TransactionsModel> txs) {
    return txs.fold<Decimal>(Decimal.zero, (sum, tx) => Math.add(sum, (tx.isCapital) ? tx.srAmount : Decimal.zero));
  }

  Decimal totalProfitLoss(List<TransactionsModel> txs, Decimal currentRate, {bool reverse = false, bool shrinkPartial = false}) {
    Decimal fl = Decimal.zero;
    Decimal ubs = Decimal.zero;
    Decimal trs = Decimal.zero;

    for (int i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isClosed || tx.balance == Decimal.zero) continue;

      final srAmount = (shrinkPartial && tx.isPartial) ? Math.multiply(Math.divide(tx.balance, tx.rrAmount), tx.srAmount) : tx.srAmount;

      trs = Math.add(trs, srAmount);

      if (tx.isFinalized) {
        fl = Math.add(fl, tx.balance);
      } else {
        ubs = Math.add(ubs, tx.balance);
      }
    }

    return Math.subtract(
      Math.add(fl, ubs == Decimal.zero ? Decimal.zero : (reverse ? Math.multiply(ubs, currentRate) : Math.divide(ubs, currentRate))),
      trs,
    );
  }

  Decimal totalProfit(List<TransactionsModel> txs, Decimal currentRate, {bool reverse = false, bool shrinkPartial = false}) {
    Decimal tpl = Decimal.zero;

    for (int i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isClosed || tx.balance == Decimal.zero) continue;

      final srAmount = (shrinkPartial && tx.isPartial) ? Math.multiply(Math.divide(tx.balance, tx.rrAmount), tx.srAmount) : tx.srAmount;

      if (tx.isFinalized) {
        if (tx.balance > srAmount) {
          tpl = Math.add(tpl, Math.subtract(tx.balance, srAmount));
        }
        continue;
      }

      if (reverse) {
        final cv = Math.multiply(tx.balance, currentRate);
        if (cv > srAmount) {
          tpl = Math.add(tpl, Math.subtract(cv, srAmount));
        }
        continue;
      }

      if (tx.balance > Math.multiply(srAmount, currentRate)) {
        tpl = Math.add(tpl, Math.subtract(Math.divide(tx.balance, currentRate), srAmount));
      }
    }

    return tpl;
  }

  Decimal totalLoss(List<TransactionsModel> txs, Decimal currentRate, {bool reverse = false, bool shrinkPartial = false}) {
    Decimal fl = Decimal.zero;
    Decimal ubs = Decimal.zero;
    Decimal urs = Decimal.zero;

    for (int i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isClosed || tx.balance == Decimal.zero) continue;

      final srAmount = (shrinkPartial && tx.isPartial) ? Math.multiply(Math.divide(tx.balance, tx.rrAmount), tx.srAmount) : tx.srAmount;

      if (tx.isFinalized) {
        if (tx.balance < srAmount) {
          fl = Math.add(fl, Math.subtract(tx.balance, srAmount));
        }
        continue;
      }

      if (reverse) {
        if (Math.multiply(tx.balance, currentRate) < srAmount) {
          ubs = Math.add(ubs, tx.balance);
          urs = Math.add(urs, srAmount);
        }
        continue;
      }

      if (tx.balance < Math.multiply(srAmount, currentRate)) {
        ubs = Math.add(ubs, tx.balance);
        urs = Math.add(urs, srAmount);
      }
    }

    if (ubs == Decimal.zero && urs == Decimal.zero) {
      return fl;
    }

    return Math.add(fl, Math.subtract(reverse ? Math.multiply(ubs, currentRate) : Math.divide(ubs, currentRate), urs));
  }

  Decimal profitLossPercentage(List<TransactionsModel> txs, Decimal currentRate, {bool reverse = false, bool shrinkPartial = false}) {
    if (txs.isEmpty) return Decimal.zero;

    final totalBalance = totalSourceBalance(txs, shrinkPartial: shrinkPartial);
    if (totalBalance == Decimal.zero) return Decimal.zero;

    final totalPL = totalProfitLoss(txs, currentRate, reverse: reverse, shrinkPartial: shrinkPartial);

    return Math.multiply(Math.divide(totalPL, totalBalance), Decimal.fromInt(100));
  }

  Decimal totalCapitalUsed(
    TransactionsModel tx, {
    List<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
    Map<String, List<TransactionsModel>>? txsByParent,
  }) {
    // if (tx.isLeaf && !(tx.isActive || tx.isPartial || tx.isFinalized)) return Decimal.zero;

    if (txs == null && txsMap == null) return Decimal.zero;
    txsMap ??= {for (final ntx in txs!) ntx.tid: ntx};

    if (tx.isRoot) {
      final children = TransactionsHelper.getLeaf(tx, ctxsMap: txsByParent, txsMap: txsMap);
      return children
          .where((ntx) => ntx.tid != tx.tid)
          .fold(Decimal.zero, (sum, ntx) => Math.add(sum, totalCapitalUsed(ntx, txsMap: txsMap, txsByParent: txsByParent)));
    }

    final root = txsMap[tx.rid];
    if (root == null || !root.isRoot || root.rrAmount <= Decimal.zero) return Decimal.zero;

    final atxs = TransactionsHelper.collectInBetweenLeaves(tx, root, txsMap: txsMap);
    if (atxs.isEmpty || atxs.last.tid != root.tid) return Decimal.zero;

    final ctxs = <TransactionsModel>[...atxs.take(atxs.length - 1).toList().reversed, tx];

    final ftx = ctxs.first;
    final ftp = txsMap[ftx.pid];
    if (ftp == null || ftp.tid != root.tid || ftp.rrId != ftx.srId) return Decimal.zero;

    Decimal bc = Math.divide(Math.multiply(root.srAmount, ftx.srAmount), root.rrAmount);
    Decimal tc = ftx.srAmount;
    Decimal op = ftx.rrId == root.rrId ? tc : (ftx.rrId == root.srId ? bc : ftx.rrAmount);

    for (int i = 1; i < ctxs.length; i++) {
      final ntx = ctxs[i];
      final ptx = txsMap[ntx.pid];
      if (ptx == null || ptx.rrId != ntx.srId || ptx.balance >= ptx.rrAmount || ptx.rrAmount <= Decimal.zero || op <= Decimal.zero) {
        return Decimal.zero;
      }

      final impliedProfit = Math.subtract(ptx.rrAmount, op);
      var pf = ptx.profitAmount > impliedProfit ? ptx.profitAmount : impliedProfit;
      var cs = ntx.srAmount;

      final stxs = TransactionsHelper.getLeaf(ptx, ctxsMap: txsByParent, txsMap: txsMap);
      for (final stx in stxs) {
        if (stx.tid == ptx.tid || stx.srId != ptx.rrId) continue;
        if (stx.tid == ntx.tid) {
          if (pf > Decimal.zero) {
            if (cs <= pf) return Decimal.zero;
            cs = Math.subtract(cs, pf);
          }
          break;
        }
        if (pf > Decimal.zero) {
          pf = stx.srAmount >= pf ? Decimal.zero : Math.subtract(pf, stx.srAmount);
        }
      }

      if (cs > op) cs = op;
      bc = Math.divide(Math.multiply(bc, cs), op);
      tc = Math.divide(Math.multiply(tc, cs), op);
      op = ntx.rrId == root.rrId ? tc : (ntx.rrId == root.srId ? bc : Math.divide(Math.multiply(ntx.rrAmount, cs), ntx.srAmount));
    }

    return bc;
  }

  Decimal totalCompoundedProfitLoss(TransactionsModel tx, {List<TransactionsModel>? txs, Map<String, TransactionsModel>? txsMap}) {
    if (!(tx.isActive || tx.isPartial || tx.isFinalized)) return Decimal.zero;

    if (txs == null && txsMap == null) return tx.profitAmount;
    txsMap ??= {for (final item in txs!) item.tid: item};

    final ptx = TransactionsHelper.getCloseTargetParent(tx, txsMap: txsMap);
    if (ptx == null) return tx.profitAmount;

    final atxs = TransactionsHelper.collectInBetweenLeaves(tx, ptx, txsMap: txsMap);
    if (atxs.isEmpty || atxs.last.tid != ptx.tid) return Decimal.zero;

    Decimal rt = Decimal.one;
    TransactionsModel ctx = tx;

    for (final stx in atxs) {
      if (stx.isRoot) {
        if (stx.rrId == tx.rrId && ctx.srId == tx.rrId) {
          return Math.subtract(tx.balance, Math.multiply(ctx.srAmount, rt));
        }
        break;
      }

      if (stx.rrAmount > Decimal.zero) {
        rt = Math.multiply(rt, Math.divide(ctx.srAmount, stx.rrAmount));
      }

      if (ptx.isLeaf && stx.tid == ptx.tid) {
        return Math.subtract(tx.balance, Math.multiply(stx.rrAmount, rt));
      }

      ctx = stx;
    }

    return Decimal.zero;
  }

  Map<String, Decimal> totalReturnedBalances(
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
    final out = <String, Decimal>{};

    for (final tx in otxs) {
      if (!tx.isClosed) continue;

      final rt = Math.subtract(
        Math.add(tx.rrAmount, out[tx.tid] ?? Decimal.zero),
        totalSourceBalance(TransactionsHelper.getLeaf(tx, ctxsMap: ctxsMap)),
      );

      if (rt > Decimal.zero) {
        final root = txsMap[tx.rid];
        final atxs = root != null ? TransactionsHelper.collectInBetweenLeaves(tx, root, txsMap: txsMap) : const <TransactionsModel>[];

        final ntxs = atxs.where((p) => p.rrId == tx.rrId).toList();
        if (ntxs.isNotEmpty) {
          TransactionsModel ttx = ntxs.last;
          for (final ntx in ntxs) {
            final cto = Math.add(totalSourceBalance(TransactionsHelper.getLeaf(ntx, ctxsMap: ctxsMap)), ntx.balance);
            final cci = Math.add(ntx.rrAmount, out[ntx.tid] ?? Decimal.zero);

            if (cto > cci) {
              ttx = ntx;
              break;
            }
          }

          out[ttx.tid] = Math.add(out[ttx.tid] ?? Decimal.zero, rt);
        }
      }
    }

    return out;
  }
}
