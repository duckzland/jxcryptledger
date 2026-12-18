import 'package:material_ui/material_ui.dart';

import '../../../core/decimal.dart';
import '../../../mixins/sortable_table.dart';
import '../../cryptos/controller.dart';
import '../controller.dart';
import '../model.dart';

mixin TransactionsMixinsSortableTable<T extends StatefulWidget, M> on State<T>, MixinsSortableTable<T, TransactionsModel> {
  late final TransactionsController txController;
  late final CryptosController crxController;

  CoreDecimal sortableRate = CoreDecimal.zero;
  bool sortableRateIsReversed = false;

  @override
  String get sortableDefaultKey => "timestamp";

  @override
  void initState() {
    super.initState();

    sortableSorters = {
      "timestamp": (col, asc) => sortableOnSort(_sortByTimestamp, "timestamp", col, asc),

      "srAmount": (col, asc) => sortableOnSort(_sortBySrAmount, "srAmount", col, asc),

      "rrAmount": (col, asc) => sortableOnSort(_sortByRrAmount, "rrAmount", col, asc),

      "balance": (col, asc) => sortableOnSort(_sortByBalance, "balance", col, asc),

      "rate": (col, asc) => sortableOnSort(_sortByRate, "rate", col, asc),

      "status": (col, asc) => sortableOnSort(_sortByStatus, "status", col, asc),

      "current": (col, asc) => sortableOnSort(_sortByCurrent, "current", col, asc),

      "profit": (col, asc) => sortableOnSort(_sortByProfit, "profit", col, asc),

      "profitPercentage": (col, asc) => sortableOnSort(_sortByProfitPercentage, "profitPercentage", col, asc),

      "capital": (col, asc) => sortableOnSort(_sortByCapital, "capital", col, asc),

      "compound": (col, asc) => sortableOnSort(_sortByCompound, "compound", col, asc),
    };
  }

  int _sortByTimestamp(TransactionsModel tx) {
    return tx.sanitizedTimestamp;
  }

  (String, CoreDecimal) _sortBySrAmount(TransactionsModel tx) {
    return (tx.isCapital ? "#" : crxController.getSymbol(tx.srId) ?? "", tx.srAmount);
  }

  (String, CoreDecimal) _sortByRrAmount(TransactionsModel tx) {
    return (tx.isCapital ? "#" : crxController.getSymbol(tx.rrId) ?? "", tx.rrAmount);
  }

  (String, CoreDecimal) _sortByBalance(TransactionsModel tx) {
    return (tx.isCapital ? "#" : crxController.getSymbol(tx.rrId) ?? "", tx.balance);
  }

  (String, CoreDecimal) _sortByRate(TransactionsModel tx) {
    return (tx.isCapital ? "#" : crxController.getSymbol(tx.rrId) ?? "##", tx.isCapital ? tx.srAmount : tx.rate);
  }

  String _sortByStatus(TransactionsModel tx) {
    return tx.statusText;
  }

  CoreDecimal _sortByCurrent(TransactionsModel tx) {
    return sortableGetCurrentValue(tx);
  }

  CoreDecimal _sortByProfit(TransactionsModel tx) {
    return sortableGetProfit(tx);
  }

  CoreDecimal _sortByProfitPercentage(TransactionsModel tx) {
    return sortableGetProfitPercentage(tx);
  }

  CoreDecimal _sortByCompound(TransactionsModel tx) {
    return sortableGetCompound(tx);
  }

  (String, CoreDecimal) _sortByCapital(TransactionsModel tx) {
    return (sortableGetCapitalSymbol(tx), sortableGetCapitalUsed(tx));
  }

  CoreDecimal sortableGetCompound(TransactionsModel tx) {
    return (tx.balance.sign == 0 || tx.isClosed) ? CoreDecimal.zero : txController.getTotalCompoundedGain(tx);
  }

  String sortableGetCapitalSymbol(TransactionsModel tx) {
    final txsMap = txController.getIndexedMap();
    final root = tx.isRoot ? tx : txsMap[tx.rid] ?? txController.getRoot(tx);
    return crxController.getSymbol(root?.srId ?? 0) ?? "";
  }

  CoreDecimal sortableGetCapitalUsed(TransactionsModel tx) {
    return txController.getTotalCapitalUsed(tx);
  }

  CoreDecimal sortableGetCurrentValue(TransactionsModel tx) {
    if (tx.isFinalized) return tx.balance;

    if (tx.isClosed || tx.balance.sign == 0 || sortableRate.sign == 0) {
      return CoreDecimal.zero;
    }

    if (sortableRateIsReversed) {
      return tx.balance * sortableRate;
    }

    return sortableRate.sign <= 0 ? CoreDecimal.zero : (tx.balance / sortableRate);
  }

  CoreDecimal sortableGetProfit(TransactionsModel tx) {
    final currentRate = sortableRate;
    if (tx.isFinalized || tx.isClosed || tx.balance.sign == 0 || currentRate.sign == 0) {
      return CoreDecimal.zero;
    }

    final currentValue = sortableGetCurrentValue(tx);
    final isActivePartial = !tx.isFinalized && tx.isPartial && !tx.isClosed && tx.balance.sign != 0;

    final currentSrAmount = isActivePartial
        ? (tx.rrAmount.sign == 0 ? CoreDecimal.zero : (tx.balance / tx.rrAmount) * tx.srAmount)
        : tx.srAmount;

    return currentValue - currentSrAmount;
  }

  CoreDecimal sortableGetProfitPercentage(TransactionsModel tx) {
    final currentRate = sortableRate;
    if (!tx.isFinalized && (tx.isClosed || tx.balance.sign == 0 || currentRate.sign == 0)) {
      return CoreDecimal.zero;
    }

    final profitLoss = sortableGetProfit(tx);
    if (profitLoss.sign == 0) return CoreDecimal.zero;

    final isActivePartial = !tx.isFinalized && tx.isPartial && !tx.isClosed && tx.balance.sign != 0;
    final currentSrAmount = isActivePartial
        ? (tx.rrAmount.sign == 0 ? CoreDecimal.zero : (tx.balance / tx.rrAmount) * tx.srAmount)
        : tx.srAmount;

    if (currentSrAmount.sign == 0) return CoreDecimal.zero;
    return (profitLoss / currentSrAmount) * CoreDecimal.fromInt(100);
  }
}
