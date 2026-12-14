import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/decimal.dart';
import '../../../core/locator.dart';
import '../../../core/utils.dart';
import '../../../widgets/numbers/flow.dart';
import '../../../widgets/text/selectable.dart';
import '../../cryptos/controller.dart';
import '../../rates/controller.dart';
import '../calculations.dart';
import '../controller.dart';
import '../model.dart';

enum TransactionsWidgetsBalanceBarDisplayType { balance, capital, profit }

class TransactionsWidgetsBalanceBar extends StatefulWidget {
  final ValueNotifier<List<String>> data;
  final TransactionsWidgetsBalanceBarDisplayType displayMode;
  final ValueChanged<TransactionsWidgetsBalanceBarDisplayType>? onToggle;

  const TransactionsWidgetsBalanceBar({
    super.key,
    required this.data,
    this.displayMode = TransactionsWidgetsBalanceBarDisplayType.balance,
    this.onToggle,
  });

  @override
  State<TransactionsWidgetsBalanceBar> createState() => _TransactionsWidgetsBalanceBarState();
}

class _TransactionsWidgetsBalanceBarState extends State<TransactionsWidgetsBalanceBar> {
  late TransactionsWidgetsBalanceBarDisplayType _displayMode = widget.displayMode;

  final _calc = TransactionCalculation();
  final Map<String, CoreDecimal> _lastKnownRates = {};
  final Map<String, CoreDecimal> _compoundCache = {};

  TransactionsController get txController => CoreLocator.getit<TransactionsController>();
  RatesController get rateController => CoreLocator.getit<RatesController>();
  CryptosController get cryptosController => CoreLocator.getit<CryptosController>();

  @override
  void initState() {
    super.initState();
    widget.data.addListener(_onDataChange);
    _onDataChange();
  }

  @override
  void dispose() {
    widget.data.removeListener(_onDataChange);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TransactionsWidgetsBalanceBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.displayMode != widget.displayMode) {
      _displayMode = widget.displayMode;
    }
  }

  @override
  Widget build(BuildContext context) {
    final snackTheme = Theme.of(context).snackBarTheme;
    final textStyle = snackTheme.contentTextStyle?.copyWith(fontWeight: AppTheme.notifyFontWeight, fontSize: AppTheme.notifyFontSize);

    return ListenableBuilder(
      listenable: widget.data,
      builder: (context, _) {
        final screenWidth = MediaQuery.sizeOf(context).width;
        final txIds = widget.data.value;

        List<String> used;
        String tooltipText;
        IconData iconUsed;

        if (txIds.isEmpty) {
          return const SizedBox.shrink();
        }

        return Positioned(
          left: 3,
          right: 3,
          bottom: 3,
          child: Material(
            elevation: snackTheme.elevation!,
            color: AppTheme.darkPurple,
            shape: snackTheme.shape,
            child: Padding(
              padding: snackTheme.insetPadding!,
              child: Row(
                spacing: 12,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: ListenableBuilder(
                      listenable: widget.data,
                      builder: (context, _) {
                        switch (_displayMode) {
                          case TransactionsWidgetsBalanceBarDisplayType.capital:
                            used = _populateCapital(txIds);
                            if (used.isEmpty) used.add("No Capital used");
                            tooltipText = "Show capital used";
                            iconUsed = Icons.payments;
                            break;
                          case TransactionsWidgetsBalanceBarDisplayType.balance:
                            used = _populateAmount(txIds);
                            tooltipText = "Show balance used";
                            iconUsed = Icons.account_balance_wallet;
                            break;
                          case TransactionsWidgetsBalanceBarDisplayType.profit:
                            used = _populateAmount(txIds);
                            if (used.isEmpty) used.add("No Profit available");
                            tooltipText = "Show profit used";
                            iconUsed = Icons.account_box;
                            break;
                        }

                        return Row(
                          spacing: 8,
                          children: [
                            if (screenWidth > 800) Text("${txIds.length} transactions selected", style: textStyle),
                            if (screenWidth > 800)
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: EdgeInsets.zero,
                                tooltip: tooltipText,
                                icon: Icon(iconUsed, color: snackTheme.contentTextStyle?.color, size: AppTheme.notifyFontSize),
                                onPressed: _toggleInfoDisplay,
                              ),
                            if (screenWidth > 800)
                              Expanded(
                                child: (used.isNotEmpty)
                                    ? SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: WidgetsTextSelectable(used.join("   "), textAlign: TextAlign.center),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  ListenableBuilder(
                    listenable: rateController,
                    builder: (context, _) {
                      final amount = _calculateAmount(txIds);
                      return amount.isNotEmpty
                          ? WidgetsNumbersFlow(key: ValueKey(amount), begin: amount, end: amount, suffix: " USDT", style: textStyle!)
                          : const SizedBox.shrink();
                    },
                  ),
                  IconButton(
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.close, color: snackTheme.contentTextStyle?.color, size: AppTheme.notifyFontSize),
                    onPressed: () {
                      widget.data.value = [];
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _onDataChange() {
    _compoundCache.clear();
    _populateProfit();
    if (_displayMode == TransactionsWidgetsBalanceBarDisplayType.profit && _compoundCache.isEmpty) {
      _displayMode = TransactionsWidgetsBalanceBarDisplayType.balance;
    }
  }

  void _toggleInfoDisplay() {
    setState(() {
      switch (_displayMode) {
        case TransactionsWidgetsBalanceBarDisplayType.capital:
          _displayMode = TransactionsWidgetsBalanceBarDisplayType.balance;
          break;
        case TransactionsWidgetsBalanceBarDisplayType.balance:
          _displayMode = _compoundCache.isNotEmpty
              ? TransactionsWidgetsBalanceBarDisplayType.profit
              : TransactionsWidgetsBalanceBarDisplayType.capital;
          break;
        case TransactionsWidgetsBalanceBarDisplayType.profit:
          _displayMode = TransactionsWidgetsBalanceBarDisplayType.capital;
          break;
      }
    });

    widget.onToggle?.call(_displayMode);
  }

  void _populateProfit() {
    final txsMap = txController.getIndexedMap();
    for (final uuid in widget.data.value) {
      final tx = txsMap[uuid] ?? txController.get(uuid);
      if (tx != null) {
        final comp = _getCompoundProfit(tx, txsMap);
        if (comp != CoreDecimal.zero) {
          _compoundCache[uuid] = comp;
        }
      }
    }
  }

  List<String> _populateCapital(List<String> txsIds) {
    final ids = txsIds = txsIds.toSet().toList();
    final txsMap = txController.getIndexedMap();
    final txsByParent = txController.getIndexedParentMap();
    final calc = TransactionCalculation();
    final capitalUsed = {};
    final List<TransactionsModel> txs = [];

    for (final uuid in ids) {
      final tx = txController.get(uuid);
      if (tx != null) {
        txs.add(tx);
      }
    }

    for (final tx in txs) {
      final ctx = tx.isRoot ? tx : txsMap[tx.rid];
      if (ctx == null) continue;
      capitalUsed[ctx.srId] =
          (capitalUsed[ctx.srId] ?? CoreDecimal.zero) +
          (tx.isRoot
              ? (tx.srAmount * ((tx.rrAmount.sign <= 0 || tx.balance >= tx.rrAmount) ? CoreDecimal.one : (tx.balance / tx.rrAmount)))
              : calc.totalCapitalUsed(tx, txsMap: txsMap, txsByParent: txsByParent));
    }

    List<String> cptUsed = [];
    for (final entry in capitalUsed.entries) {
      if (entry.value <= CoreDecimal.zero) continue;
      final symbol = cryptosController.getSymbol(entry.key) ?? 'Unknown Coin';
      cptUsed.add("${CoreUtils.formatSmartDecimal(entry.value)} $symbol");
    }

    return cptUsed;
  }

  List<String> _populateAmount(List<String> txsIds) {
    final ids = txsIds.toSet().toList();
    final txsMap = txController.getIndexedMap();
    final amountUsed = {};
    final List<TransactionsModel> txs = [];

    for (final uuid in ids) {
      final tx = txsMap[uuid] ?? txController.get(uuid);
      if (tx != null) {
        txs.add(tx);
      }
    }

    for (final tx in txs) {
      final v = (_displayMode == TransactionsWidgetsBalanceBarDisplayType.profit) ? _getCompoundProfit(tx, txsMap) : tx.balance;
      if (v == CoreDecimal.zero) {
        continue;
      }

      amountUsed[tx.rrId] = (amountUsed[tx.rrId] ?? CoreDecimal.zero) + v;
    }

    final List<String> result = [];
    for (final entry in amountUsed.entries) {
      final symbol = cryptosController.getSymbol(entry.key) ?? 'Unknown Coin';
      result.add("${CoreUtils.formatSmartDecimal(entry.value)} $symbol");
    }

    return result;
  }

  String _calculateAmount(List<String> txsIds) {
    final ids = txsIds = txsIds.toSet().toList();
    final txsMap = txController.getIndexedMap();
    final List<TransactionsModel> txs = [];

    for (final uuid in ids) {
      final tx = txsMap[uuid] ?? txController.get(uuid);
      if (tx != null) {
        txs.add(tx);
      }
    }

    CoreDecimal balance = CoreDecimal.zero;

    for (final tx in txs) {
      final pair = "${tx.rrId}-825";
      final storedRate = rateController.getStoredRate(tx.rrId, 825);
      if (storedRate > CoreDecimal.zero) {
        _lastKnownRates[pair] = storedRate;
      } else {
        rateController.addQueue(tx.rrId, 825, force: true);
      }

      final rate = storedRate > CoreDecimal.zero ? storedRate : _lastKnownRates[pair];
      if (rate == null) continue;

      final v = (_displayMode == TransactionsWidgetsBalanceBarDisplayType.profit) ? _getCompoundProfit(tx, txsMap) : tx.balance;
      if (v == CoreDecimal.zero) {
        continue;
      }

      balance = balance + (v * rate);
    }

    return (balance > CoreDecimal.zero) ? CoreUtils.formatSmartDecimal(balance) : "";
  }

  CoreDecimal _getCompoundProfit(TransactionsModel tx, Map<String, TransactionsModel> txsMap) {
    var cached = _compoundCache[tx.tid];
    if (cached == null) {
      final res = _calc.totalCompoundedProfitLoss(tx, txsMap: txsMap);
      if (res != CoreDecimal.zero) {
        cached = _compoundCache[tx.tid] = res;
      }
    }

    return cached ?? CoreDecimal.zero;
  }
}
