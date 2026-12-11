import 'package:decimal/decimal.dart';

import '../../core/math.dart';
import 'helper.dart';
import 'model.dart';

class TransactionCalculation {
  const TransactionCalculation();

  Map<String, Decimal> spreadByWeights(Decimal amount, Iterable<TransactionsModel> transactions, Map<String, Decimal> weights) {
    final txList = transactions.toList();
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

  Map<String, Decimal> spreadAmount(Decimal amount, Iterable<TransactionsModel> transactions) {
    final txList = transactions.toList();
    return spreadByWeights(amount, txList, {for (final tx in txList) tx.uuid: tx.balance});
  }

  Decimal averageExchangedRate(List<TransactionsModel> txs, {bool reverse = false}) {
    Decimal totalRate = Decimal.zero;
    int count = 0;

    for (int i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.rrAmount <= Decimal.zero) continue;

      final rate = reverse ? tx.reverseRate : tx.rate;
      if (rate != Decimal.zero) {
        totalRate = Math.add(totalRate, rate);
      }
      count++;
    }

    return count > 0 ? Math.divide(totalRate, count.toDecimal()) : Decimal.zero;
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
    Decimal finalizedBalanceSum = Decimal.zero;
    Decimal unfinalizedBalanceSum = Decimal.zero;
    Decimal totalSrSum = Decimal.zero;

    for (int i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isClosed || tx.balance == Decimal.zero) continue;

      final srAmount = (shrinkPartial && tx.isPartial) ? Math.multiply(Math.divide(tx.balance, tx.rrAmount), tx.srAmount) : tx.srAmount;

      totalSrSum = Math.add(totalSrSum, srAmount);

      if (tx.isFinalized) {
        finalizedBalanceSum = Math.add(finalizedBalanceSum, tx.balance);
      } else {
        unfinalizedBalanceSum = Math.add(unfinalizedBalanceSum, tx.balance);
      }
    }

    final unfinalizedValue = unfinalizedBalanceSum == Decimal.zero
        ? Decimal.zero
        : (reverse ? Math.multiply(unfinalizedBalanceSum, currentRate) : Math.divide(unfinalizedBalanceSum, currentRate));

    final totalValue = Math.add(finalizedBalanceSum, unfinalizedValue);
    return Math.subtract(totalValue, totalSrSum);
  }

  Decimal totalProfit(List<TransactionsModel> txs, Decimal currentRate, {bool reverse = false, bool shrinkPartial = false}) {
    Decimal totalPL = Decimal.zero;

    for (int i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isClosed || tx.balance == Decimal.zero) continue;

      final srAmount = (shrinkPartial && tx.isPartial) ? Math.multiply(Math.divide(tx.balance, tx.rrAmount), tx.srAmount) : tx.srAmount;

      if (tx.isFinalized) {
        if (tx.balance > srAmount) {
          totalPL = Math.add(totalPL, Math.subtract(tx.balance, srAmount));
        }
        continue;
      }

      if (reverse) {
        final currentValue = Math.multiply(tx.balance, currentRate);
        if (currentValue > srAmount) {
          totalPL = Math.add(totalPL, Math.subtract(currentValue, srAmount));
        }
        continue;
      }

      if (tx.balance > Math.multiply(srAmount, currentRate)) {
        final currentValue = Math.divide(tx.balance, currentRate);
        totalPL = Math.add(totalPL, Math.subtract(currentValue, srAmount));
      }
    }

    return totalPL;
  }

  Decimal totalLoss(List<TransactionsModel> txs, Decimal currentRate, {bool reverse = false, bool shrinkPartial = false}) {
    Decimal finalizedLoss = Decimal.zero;
    Decimal unfinalizedBalanceSum = Decimal.zero;
    Decimal unfinalizedSrSum = Decimal.zero;

    for (int i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isClosed || tx.balance == Decimal.zero) continue;

      final srAmount = (shrinkPartial && tx.isPartial) ? Math.multiply(Math.divide(tx.balance, tx.rrAmount), tx.srAmount) : tx.srAmount;

      if (tx.isFinalized) {
        if (tx.balance < srAmount) {
          finalizedLoss = Math.add(finalizedLoss, Math.subtract(tx.balance, srAmount));
        }
        continue;
      }

      if (reverse) {
        if (Math.multiply(tx.balance, currentRate) < srAmount) {
          unfinalizedBalanceSum = Math.add(unfinalizedBalanceSum, tx.balance);
          unfinalizedSrSum = Math.add(unfinalizedSrSum, srAmount);
        }
        continue;
      }

      if (tx.balance < Math.multiply(srAmount, currentRate)) {
        unfinalizedBalanceSum = Math.add(unfinalizedBalanceSum, tx.balance);
        unfinalizedSrSum = Math.add(unfinalizedSrSum, srAmount);
      }
    }

    if (unfinalizedBalanceSum == Decimal.zero && unfinalizedSrSum == Decimal.zero) {
      return finalizedLoss;
    }

    final unfinalizedValue = reverse ? Math.multiply(unfinalizedBalanceSum, currentRate) : Math.divide(unfinalizedBalanceSum, currentRate);

    return Math.add(finalizedLoss, Math.subtract(unfinalizedValue, unfinalizedSrSum));
  }

  Decimal profitLossPercentage(List<TransactionsModel> txs, Decimal currentRate, {bool reverse = false, bool shrinkPartial = false}) {
    if (txs.isEmpty) return Decimal.zero;

    final totalBalance = totalSourceBalance(txs, shrinkPartial: shrinkPartial);
    if (totalBalance == Decimal.zero) return Decimal.zero;

    final totalPL = totalProfitLoss(txs, currentRate, reverse: reverse, shrinkPartial: shrinkPartial);

    return Math.multiply(Math.divide(totalPL, totalBalance), Decimal.fromInt(100));
  }

  Decimal totalCapitalUsed(
    TransactionsModel leaf, {
    List<TransactionsModel>? txs,
    Map<String, TransactionsModel>? txsMap,
    Map<String, List<TransactionsModel>>? txsByParent,
  }) {
    if (txs == null && txsMap == null) return Decimal.zero;
    txsMap ??= {for (final tx in txs!) tx.tid: tx};

    if (leaf.isRoot) {
      final children = TransactionsHelper.getLeaf(leaf, childrenMap: txsByParent, txsMap: txsMap);
      return children
          .where((tx) => tx.tid != leaf.tid)
          .fold(Decimal.zero, (sum, tx) => Math.add(sum, totalCapitalUsed(tx, txsMap: txsMap, txsByParent: txsByParent)));
    }

    final root = txsMap[leaf.rid];
    if (root == null || !root.isRoot || root.rrAmount <= Decimal.zero) return Decimal.zero;

    final ancestors = TransactionsHelper.collectInBetweenLeaves(leaf, root, txsMap: txsMap);
    if (ancestors.isEmpty || ancestors.last.tid != root.tid) return Decimal.zero;

    final chain = <TransactionsModel>[...ancestors.take(ancestors.length - 1).toList().reversed, leaf];
    for (int i = 0; i < chain.length; i++) {
      final parent = i == 0 ? root : chain[i - 1];
      if (parent.rrId != chain[i].srId) return Decimal.zero;
    }

    final first = chain.first;
    Decimal baseCap = Math.divide(Math.multiply(root.srAmount, first.srAmount), root.rrAmount);
    Decimal treeCap = first.srAmount;
    Decimal outPrin = first.rrId == root.rrId ? treeCap : (first.rrId == root.srId ? baseCap : first.rrAmount);

    for (int i = 1; i < chain.length; i++) {
      final parent = chain[i - 1];
      final node = chain[i];
      if (parent.balance >= parent.rrAmount || parent.rrAmount <= Decimal.zero || outPrin <= Decimal.zero) {
        return Decimal.zero;
      }

      final impliedProfit = Math.subtract(parent.rrAmount, outPrin);
      var profit = parent.profitAmount > impliedProfit ? parent.profitAmount : impliedProfit;
      var consumed = node.srAmount;

      final siblings = TransactionsHelper.getLeaf(parent, childrenMap: txsByParent, txsMap: txsMap);
      for (final sib in siblings) {
        if (sib.tid == parent.tid || sib.srId != parent.rrId) continue;
        if (sib.tid == node.tid) {
          if (profit > Decimal.zero) {
            if (consumed <= profit) return Decimal.zero;
            consumed = Math.subtract(consumed, profit);
          }
          break;
        }
        if (profit > Decimal.zero) {
          profit = sib.srAmount >= profit ? Decimal.zero : Math.subtract(profit, sib.srAmount);
        }
      }

      if (consumed > outPrin) consumed = outPrin;
      baseCap = Math.divide(Math.multiply(baseCap, consumed), outPrin);
      treeCap = Math.divide(Math.multiply(treeCap, consumed), outPrin);
      outPrin = node.rrId == root.rrId
          ? treeCap
          : (node.rrId == root.srId ? baseCap : Math.divide(Math.multiply(node.rrAmount, consumed), node.srAmount));
    }

    return baseCap;
  }

  Decimal totalCompoundedProfitLoss(TransactionsModel tx, {List<TransactionsModel>? txs, Map<String, TransactionsModel>? txsMap}) {
    if (txs == null && txsMap == null) return tx.profitAmount;
    txsMap ??= {for (final item in txs!) item.tid: item};

    final ptx = TransactionsHelper.getCloseTargetParent(tx, txsMap: txsMap);
    if (ptx == null) return tx.profitAmount;

    final ascendants = TransactionsHelper.collectInBetweenLeaves(tx, ptx, txsMap: txsMap);
    if (ascendants.isEmpty || ascendants.last.tid != ptx.tid) return Decimal.zero;

    Decimal rt = Decimal.one;
    TransactionsModel ctx = tx;

    for (final stx in ascendants) {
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
    Map<String, List<TransactionsModel>>? childrenMap,
  }) {
    txsMap ??= {for (final tx in txs) tx.tid: tx};

    if (childrenMap == null) {
      childrenMap = <String, List<TransactionsModel>>{};
      for (final tx in txs) {
        if (tx.pid.isNotEmpty && tx.pid != '0') {
          (childrenMap[tx.pid] ??= <TransactionsModel>[]).add(tx);
        }
      }
    }

    int depthOf(TransactionsModel tx) {
      final root = txsMap![tx.rid];
      if (root == null || tx.isRoot) return 0;
      return TransactionsHelper.collectInBetweenLeaves(tx, root, txsMap: txsMap).length;
    }

    final ordered = [...txs]..sort((a, b) => depthOf(b).compareTo(depthOf(a)));
    final returnedBalances = <String, Decimal>{};

    for (final tx in ordered) {
      if (!tx.isClosed) continue;

      final spent = totalSourceBalance(TransactionsHelper.getLeaf(tx, childrenMap: childrenMap));
      final available = Math.add(tx.rrAmount, returnedBalances[tx.tid] ?? Decimal.zero);
      final returned = Math.subtract(available, spent);

      if (returned > Decimal.zero) {
        final root = txsMap[tx.rid];
        final ascendants = root != null ? TransactionsHelper.collectInBetweenLeaves(tx, root, txsMap: txsMap) : const <TransactionsModel>[];

        final candidates = ascendants.where((p) => p.rrId == tx.rrId).toList();
        if (candidates.isNotEmpty) {
          TransactionsModel target = candidates.last;
          for (final candidate in candidates) {
            final candidateSpent = totalSourceBalance(TransactionsHelper.getLeaf(candidate, childrenMap: childrenMap));
            final candidateTotalOut = Math.add(candidateSpent, candidate.balance);
            final candidateCurrentIn = Math.add(candidate.rrAmount, returnedBalances[candidate.tid] ?? Decimal.zero);

            if (candidateTotalOut > candidateCurrentIn) {
              target = candidate;
              break;
            }
          }

          returnedBalances[target.tid] = Math.add(returnedBalances[target.tid] ?? Decimal.zero, returned);
        }
      }
    }

    return returnedBalances;
  }
}
