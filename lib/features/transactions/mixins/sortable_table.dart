import 'package:material_ui/material_ui.dart';

import '../../../core/decimal.dart';
import '../../../mixins/sortable_table.dart';
import '../../cryptos/controller.dart';
import '../controller.dart';
import '../model.dart';

mixin TransactionsMixinsSortableTable<T extends StatefulWidget> on State<T>, MixinsSortableTable<T> {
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

  int _sortByTimestamp(Map<String, dynamic> d) {
    if (!d.containsKey('tx')) return 0;
    final tx = d['tx'] as TransactionsModel?;
    return tx?.sanitizedTimestamp ?? 0;
  }

  (String, CoreDecimal) _sortBySrAmount(Map<String, dynamic> d) {
    final tx = d['tx'] as TransactionsModel?;
    if (tx == null) return ("", CoreDecimal.zero);

    final symbol = tx.isCapital ? "#" : (d.containsKey('_sourceSymbol') ? d['_sourceSymbol'] as String : "");

    final value = tx.srAmount;

    return (symbol, value);
  }

  (String, CoreDecimal) _sortByRrAmount(Map<String, dynamic> d) {
    final tx = d['tx'] as TransactionsModel?;
    if (tx == null) return ("", CoreDecimal.zero);

    final symbol = tx.isCapital ? "#" : (d.containsKey('_resultSymbol') ? d['_resultSymbol'] as String : "");

    final value = tx.rrAmount;

    return (symbol, value);
  }

  (String, CoreDecimal) _sortByBalance(Map<String, dynamic> d) {
    final tx = d['tx'] as TransactionsModel?;
    if (tx == null) return ("", CoreDecimal.zero);

    final symbol = tx.isCapital ? "#" : (d.containsKey('_resultSymbol') ? d['_resultSymbol'] as String : "");

    final value = tx.balance;

    return (symbol, value);
  }

  (String, CoreDecimal) _sortByRate(Map<String, dynamic> d) {
    final tx = d['tx'] as TransactionsModel?;
    if (tx == null) return ("", CoreDecimal.zero);

    final symbol = tx.isCapital ? "#" : (d.containsKey('_resultSymbol') ? d['_resultSymbol'] as String : "##");

    final value = tx.isCapital ? tx.srAmount : tx.rate;

    return (symbol, value);
  }

  String _sortByStatus(Map<String, dynamic> d) {
    if (!d.containsKey('tx')) return "";
    final tx = d['tx'] as TransactionsModel?;
    return tx?.statusText ?? "";
  }

  CoreDecimal _sortByCurrent(Map<String, dynamic> d) {
    return d['_current'] ??= sortableGetCurrentValue(d);
  }

  CoreDecimal _sortByProfit(Map<String, dynamic> d) {
    return d['_profit'] ??= sortableGetProfit(d);
  }

  CoreDecimal _sortByProfitPercentage(Map<String, dynamic> d) {
    return d['_profitPercentage'] ??= sortableGetProfitPercentage(d);
  }

  CoreDecimal _sortByCompound(Map<String, dynamic> d) {
    return d['_compound'] ??= sortableGetCompound(d);
  }

  (String, CoreDecimal) _sortByCapital(Map<String, dynamic> d) {
    return (d['_capitalSymbol'] ??= sortableGetCapitalSymbol(d), d['_capitalUsed'] ??= sortableGetCapitalUsed(d));
  }

  CoreDecimal sortableGetCompound(Map<String, dynamic> d) {
    final tx = d['tx'] as TransactionsModel?;
    if (tx == null || tx.balance.sign == 0 || tx.isClosed) return CoreDecimal.zero;

    return txController.getCompoundedGain(tx);
  }

  String sortableGetCapitalSymbol(Map<String, dynamic> d) {
    final tx = d['tx'] as TransactionsModel?;
    if (tx == null) return "";

    final txsMap = txController.getIndexedMap();
    final root = tx.isRoot ? tx : txsMap[tx.rid] ?? txController.getRoot(tx);
    return crxController.getSymbol(root?.srId ?? 0) ?? "";
  }

  CoreDecimal sortableGetCapitalUsed(Map<String, dynamic> d) {
    final tx = d['tx'] as TransactionsModel?;
    if (tx == null) return CoreDecimal.zero;
    return txController.getCapitalUsed(tx);
  }

  CoreDecimal sortableGetCurrentValue(Map<String, dynamic> d) {
    final tx = d['tx'] as TransactionsModel?;
    if (tx == null) return CoreDecimal.zero;
    if (tx.isFinalized) return tx.balance;

    if (tx.isClosed || tx.balance.sign == 0 || sortableRate.sign == 0) {
      return CoreDecimal.zero;
    }

    if (sortableRateIsReversed) {
      return tx.balance * sortableRate;
    }

    return sortableRate.sign <= 0 ? CoreDecimal.zero : (tx.balance / sortableRate);
  }

  CoreDecimal sortableGetProfit(Map<String, dynamic> d) {
    final tx = d['tx'] as TransactionsModel?;
    if (tx == null) return CoreDecimal.zero;

    final currentRate = sortableRate;
    if (!tx.isFinalized && (tx.isClosed || tx.balance.sign == 0 || currentRate.sign == 0)) {
      return CoreDecimal.zero;
    }

    final currentValue = d['_current'] ??= sortableGetCurrentValue(d);
    final isActivePartial = !tx.isFinalized && tx.isPartial && !tx.isClosed && tx.balance.sign != 0;

    final currentSrAmount = isActivePartial
        ? (tx.rrAmount.sign == 0 ? CoreDecimal.zero : (tx.balance / tx.rrAmount) * tx.srAmount)
        : tx.srAmount;

    return currentValue - currentSrAmount;
  }

  CoreDecimal sortableGetProfitPercentage(Map<String, dynamic> d) {
    final tx = d['tx'] as TransactionsModel?;
    if (tx == null) return CoreDecimal.zero;

    final currentRate = sortableRate;
    if (!tx.isFinalized && (tx.isClosed || tx.balance.sign == 0 || currentRate.sign == 0)) {
      return CoreDecimal.zero;
    }

    final profitLoss = d['_profit'] ??= sortableGetProfit(d);
    if (profitLoss.sign == 0) return CoreDecimal.zero;

    final isActivePartial = !tx.isFinalized && tx.isPartial && !tx.isClosed && tx.balance.sign != 0;
    final currentSrAmount = isActivePartial
        ? (tx.rrAmount.sign == 0 ? CoreDecimal.zero : (tx.balance / tx.rrAmount) * tx.srAmount)
        : tx.srAmount;

    if (currentSrAmount.sign == 0) return CoreDecimal.zero;
    return (profitLoss / currentSrAmount) * CoreDecimal.fromInt(100);
  }
}
