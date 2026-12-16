import 'package:material_ui/material_ui.dart';

import '../../../core/decimal.dart';
import '../../../mixins/sortable_table.dart';
import '../model.dart';

mixin TransactionsMixinsSortableTable<T extends StatefulWidget> on State<T>, MixinsSortableTable<T> {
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
    if (!d.containsKey('_current')) return CoreDecimal.zero;
    return d['_current'] as CoreDecimal;
  }

  CoreDecimal _sortByProfit(Map<String, dynamic> d) {
    if (!d.containsKey('_profit')) return CoreDecimal.zero;
    return d['_profit'] as CoreDecimal;
  }

  CoreDecimal _sortByProfitPercentage(Map<String, dynamic> d) {
    if (!d.containsKey('_profitPercentage')) return CoreDecimal.zero;
    return d['_profitPercentage'] as CoreDecimal;
  }

  CoreDecimal _sortByCompound(Map<String, dynamic> d) {
    return d['_compound'] as CoreDecimal;
  }

  (String, CoreDecimal) _sortByCapital(Map<String, dynamic> d) {
    final symbol = d.containsKey('_capitalSymbol') ? d['_capitalSymbol'] as String : "";

    final used = d.containsKey('_capitalUsed') ? d['_capitalUsed'] as CoreDecimal : CoreDecimal.zero;

    return (symbol, used);
  }
}
