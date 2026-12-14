import 'package:material_ui/material_ui.dart';

import '../../../core/decimal.dart';
import '../../../core/locator.dart';
import '../../../core/utils.dart';
import '../../../mixins/state.dart';
import '../../../mixins/table.dart';
import '../../../widgets/table/column.dart';
import '../../../widgets/table/row.dart';
import '../../../widgets/table/table.dart';
import '../../../widgets/virtualized/table.dart';
import '../../../widgets/text/balance.dart';
import '../../../widgets/buttons/action.dart';
import '../../../widgets/text/selectable.dart';
import '../../cryptos/controller.dart';
import '../../rates/controller.dart';
import '../controller.dart';
import '../model.dart';

class TransactionsDialogsBalanceSnapshots extends StatefulWidget {
  final TransactionsModel? initialData;
  final TransactionsModel? parent;

  const TransactionsDialogsBalanceSnapshots({super.key, this.initialData, this.parent});

  @override
  State<TransactionsDialogsBalanceSnapshots> createState() => _TransactionsDialogsBalanceSnapshotsState();
}

class _TransactionsDialogsBalanceSnapshotsState extends State<TransactionsDialogsBalanceSnapshots>
    with MixinsState, MixinsTable<TransactionsDialogsBalanceSnapshots> {
  CryptosController get _cryptoController => CoreLocator.getit<CryptosController>();
  TransactionsController get _txController => CoreLocator.getit<TransactionsController>();
  RatesController get _rateController => CoreLocator.getit<RatesController>();

  final Map<int, CoreDecimal> _cachedRates = {};

  CoreDecimal get tradeCapital {
    final data = widget.initialData;
    return data?.srAmount ?? CoreDecimal.zero;
  }

  String get tradeSourceSymbol {
    final data = widget.initialData;
    if (data == null) return "";

    return _cryptoController.getSymbol(data.srId) ?? "";
  }

  int get tradeSourceId {
    final data = widget.initialData;
    return data?.srId ?? 0;
  }

  List<TransactionsModel> get tradableLeaves {
    final data = widget.initialData;
    if (data == null) return [];

    final leaves = _txController.collectTradableLeaves(data);
    if (data.isPartial) {
      leaves.insert(0, data);
    }

    return leaves;
  }

  List<TransactionsModel> get finalizedLeaves {
    final data = widget.initialData;
    if (data == null) return [];

    final leaves = _txController.collectFinalizedLeaves(data);
    if (data.isPartial) {
      leaves.insert(0, data);
    }

    return leaves;
  }

  @override
  double get tableHeightOffset {
    final ttl = _getTotalAmount(tradableLeaves);
    return ttl == null ? 130 : 130 + (2 * tableRowHeight);
  }

  @override
  double get tableHeadingHeightOffset => 0;

  final ScrollController tableScrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    _rateController.addListener(_onControllerChanged);
    _populateRates();
    tableBuildColumns();
    tablePopulateData();
  }

  @override
  void dispose() {
    _rateController.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {
      tablePopulateData();
    });
  }

  void _populateRates() {
    for (final tx in tradableLeaves) {
      CoreDecimal rate = _rateController.getStoredRate(tx.rrId, tradeSourceId);
      if (rate == CoreDecimal.fromInt(-9999)) {
        _rateController.addQueue(tx.rrId, tradeSourceId, force: true);
      } else {
        _cachedRates[tx.rrId] = rate;
      }
    }
  }

  @override
  double tableCalculateAdjustedMaxHeight() {
    double maxHeight = states.get('viewport-height', defaultValue: -1.00);
    final footerHeight = (tableHeadingHeight * 2) + 12.0;
    final chromeHeight = tableHeadingHeight + tableHeadingHeightOffset + footerHeight;

    final suggestedHeight = (tableData.length * tableRowHeight) + chromeHeight;
    final minimumHeight = (tableMinimumRowEntries * tableRowHeight) + chromeHeight + tableHeightOffset;

    if (maxHeight < minimumHeight) {
      return suggestedHeight;
    }

    maxHeight -= tableHeightOffset;
    maxHeight = maxHeight * tableHeightPercentageFromViewport;
    if (maxHeight > 0 && suggestedHeight > maxHeight) {
      final rowsFit = ((maxHeight - chromeHeight) / tableRowHeight).floor();

      int clampedRows;
      if (tableData.length >= tableMinimumRowEntries) {
        clampedRows = rowsFit < tableMinimumRowEntries ? tableMinimumRowEntries : rowsFit;
      } else {
        clampedRows = rowsFit;
      }

      if (clampedRows > tableData.length) {
        clampedRows = tableData.length;
      }

      return (clampedRows * tableRowHeight) + chromeHeight;
    }

    return suggestedHeight;
  }

  List<Map<String, dynamic>> tablePopulateData() {
    tableData = <Map<String, dynamic>>[];

    for (final tx in tradableLeaves) {
      final sourceSymbol = _cryptoController.getSymbol(tx.srId) ?? 'Unknown Coin';
      final resultSymbol = _cryptoController.getSymbol(tx.rrId) ?? 'Unknown Coin';
      CoreDecimal rate = _rateController.getStoredRate(tx.rrId, tradeSourceId);

      if (rate == CoreDecimal.fromInt(-9999)) {
        if (_cachedRates[tx.rrId] != null) {
          rate = _cachedRates[tx.rrId]!;
        }
      } else {
        _cachedRates[tx.rrId] = rate;
      }

      final amount = rate == CoreDecimal.fromInt(-9999) ? CoreDecimal.zero : tx.balance * rate;

      tableData.add({
        'date': tx.timestampAsFormattedDate,
        'transaction': tx.rrId == tradeSourceId
            ? 'Balance ${tx.balanceText} $resultSymbol'
            : '${tx.srAmountText} $sourceSymbol → ${tx.rrAmountText} $resultSymbol',
        'balance': '${tx.balanceText} $resultSymbol',
        'rate': rate == CoreDecimal.fromInt(-9999) || tx.rrId == tradeSourceId
            ? "-"
            : "1 $resultSymbol = ${CoreUtils.formatSmartDecimal(rate)} $tradeSourceSymbol",
        'amount': rate == CoreDecimal.fromInt(-9999) ? "" : "${CoreUtils.formatSmartDecimal(amount)} $tradeSourceSymbol",
        'uuid': tx.uuid,
        'tx': tx,
      });
    }

    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    if (tableColumns.isEmpty) {
      tableColumns = [
        WidgetsTableColumn(label: Text('Date '), fixedWidth: 100),
        WidgetsTableColumn(label: Text('Transactions ')),
        WidgetsTableColumn(label: Text('Balance ')),
        WidgetsTableColumn(label: Text('Market Rate ')),
        WidgetsTableColumn(label: Text('Return ')),
      ];
    }
    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(Map<String, dynamic> row) {
    return WidgetsTableRow(
      key: ValueKey(row['uuid']),
      cells: [
        WidgetsTextSelectable(row['date'] ?? ''),
        WidgetsTextSelectable(row['transaction'] ?? ''),
        WidgetsTextSelectable(row['balance'] ?? ''),
        WidgetsTextSelectable(row['rate'] ?? ''),
        WidgetsTextSelectable(row['amount'] ?? ''),
      ],
    );
  }

  Widget tableBuild() {
    return SizedBox(
      width: double.infinity,
      height: tableCalculateAdjustedMaxHeight(),
      child: WidgetsVirtualizedTable<Map<String, dynamic>>(
        vController: tableScrollController,
        data: tableData,
        rowBuilder: tableBuildRow,
        columnCount: tableColumns.length,
        lateRefresh: true,
        childBuilder: (rows, hController) {
          final ttl = _getTotalAmount(tradableLeaves) ?? CoreDecimal.zero;
          final ttf = _getTotalFinalizedAmount(finalizedLeaves) ?? CoreDecimal.zero;
          final total = '${CoreUtils.formatSmartDecimal(ttl)} $tradeSourceSymbol';
          final totalFinalized = '${CoreUtils.formatSmartDecimal(ttf)} $tradeSourceSymbol';
          final pl = (ttl - tradeCapital);

          return WidgetsTable(
            vController: tableScrollController,
            hController: hController,
            minWidth: 800,
            showFooter: ttl != CoreDecimal.zero,
            showCheckbox: false,
            empty: Center(
              child: Text("No transactions available", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
            ),
            columns: tableColumns,
            rows: rows,
            footers: [
              WidgetsTableRow(
                cells: [
                  Text('Total Capital', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text('', style: TextStyle(fontWeight: FontWeight.bold)),
                  WidgetsTextSelectable(
                    "${CoreUtils.formatSmartDecimal(tradeCapital)} $tradeSourceSymbol",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text('Total Return', style: TextStyle(fontWeight: FontWeight.bold)),
                  WidgetsTextSelectable(total, style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              WidgetsTableRow(
                cells: [
                  Text('Profit/Loss', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text('', style: TextStyle(fontWeight: FontWeight.bold)),
                  WidgetsTextBalance(
                    text: "${CoreUtils.formatSmartDecimal(pl)} $tradeSourceSymbol",
                    value: pl.toDouble(),
                    selectable: true,
                  ),
                  Text('Total Finalized', style: TextStyle(fontWeight: FontWeight.bold)),
                  WidgetsTextSelectable(totalFinalized, style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: EdgeInsets.all(24),
      constraints: BoxConstraints(maxWidth: 1200),
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            children: [_buildTitle(), tableBuild(), _buildButtonPanel()],
          ),
        ),
      ),
    );
  }

  CoreDecimal? _getTotalAmount(List<TransactionsModel> txs) {
    CoreDecimal? total;

    for (final tx in txs) {
      CoreDecimal rate = _rateController.getStoredRate(tx.rrId, tradeSourceId);

      if (rate == CoreDecimal.fromInt(-9999) && _cachedRates[tx.rrId] != null) {
        rate = _cachedRates[tx.rrId]!;
      }

      final amount = rate == CoreDecimal.fromInt(-9999) ? CoreDecimal.zero : tx.balance * rate;

      if (rate != CoreDecimal.fromInt(-9999)) {
        total = (total ?? CoreDecimal.zero) + amount;
      }
    }

    return total;
  }

  CoreDecimal? _getTotalFinalizedAmount(List<TransactionsModel> txs) {
    CoreDecimal? total;

    for (final tx in txs) {
      if (!tx.isFinalized) continue;
      CoreDecimal rate = _rateController.getStoredRate(tx.rrId, tradeSourceId);

      if (rate == CoreDecimal.fromInt(-9999) && _cachedRates[tx.rrId] != null) {
        rate = _cachedRates[tx.rrId]!;
      }

      final amount = rate == CoreDecimal.fromInt(-9999) ? CoreDecimal.zero : tx.balance * rate;

      if (rate != CoreDecimal.fromInt(-9999)) {
        total = (total ?? CoreDecimal.zero) + amount;
      }
    }

    return total;
  }

  Widget _buildTitle() {
    return Text("Balance Snapshot", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18));
  }

  Widget _buildButtonPanel() {
    return Padding(
      padding: EdgeInsets.only(top: 15.0, bottom: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [WidgetsButtonsAction(label: 'Close', onPressed: (_) => Navigator.pop(context))],
      ),
    );
  }
}
