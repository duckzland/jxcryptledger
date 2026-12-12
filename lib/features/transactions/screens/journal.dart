import 'package:material_ui/material_ui.dart';
import 'package:jxledger/widgets/table/row.dart';

import '../../../core/locator.dart';
import '../../../core/scrollto.dart';
import '../../../mixins/scrollto_table.dart';
import '../../../mixins/sortable_table.dart';
import '../../../mixins/state.dart';
import '../../../mixins/table.dart';
import '../../../widgets/panel.dart';
import '../../../widgets/table/column.dart';
import '../../../widgets/table/table.dart';
import '../../../widgets/virtualized/table.dart';
import '../../../widgets/text/selectable.dart';
import '../../../widgets/with_tooltip.dart';
import '../../cryptos/controller.dart';
import '../mixins/sortable_table.dart';
import '../widgets/buttons/action.dart';
import '../widgets/status_text.dart';
import '../dialogs/details.dart';
import '../mixins/flags.dart';
import '../model.dart';
import '../controller.dart';

class TransactionsJournalView extends StatefulWidget {
  final List<TransactionsModel> transactions;
  final Map<String, Map<TransactionsFlagsType, bool>> txsFlags;
  final int filterMode;
  final VoidCallback onStatusChanged;

  const TransactionsJournalView({
    super.key,
    required this.transactions,
    required this.txsFlags,
    required this.filterMode,
    required this.onStatusChanged,
  });

  @override
  State<TransactionsJournalView> createState() => _TransactionsJournalViewState();
}

class _TransactionsJournalViewState extends State<TransactionsJournalView>
    with
        MixinsState,
        MixinsTable<TransactionsJournalView>,
        AutomaticKeepAliveClientMixin,
        MixinsSortableTable<TransactionsJournalView>,
        MixinsScrollToTable<TransactionsJournalView, TransactionsModel>,
        TransactionsMixinsSortableTable<TransactionsJournalView>,
        TransactionsMixinsFlags {
  CryptosController get _cryptosController => CoreLocator.getit<CryptosController>();

  int _filterMode = 0;
  int _txsVersion = 0;

  bool _shouldKeepAlive = true;

  @override
  String get sortableKey => "tx-group-journal";

  @override
  final scrollToUtil = ScrollTo('tx-group-offset-journal');

  @override
  bool get wantKeepAlive => _shouldKeepAlive;

  @override
  void initState() {
    super.initState();

    _filterMode = widget.filterMode;

    txController = CoreLocator.getit<TransactionsController>();

    _txsVersion = txController.version;

    txs = widget.transactions;
    fxs = widget.txsFlags;
    txs = _processTx();

    tableBuildColumns();
    tablePopulateData();

    sortableApplySorting(pauseRefresh: true);
  }

  @override
  void deactivate() {
    _shouldKeepAlive = false;
    updateKeepAlive();
    super.deactivate();
  }

  @override
  void dispose() {
    scrollToUtil.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TransactionsJournalView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!mounted) {
      return;
    }

    if (widget.filterMode != oldWidget.filterMode) {
      _filterMode = widget.filterMode;
      txs = widget.transactions;
      fxs = widget.txsFlags;
      txs = _processTx();
      tablePopulateData();
      sortableApplySorting();
      return;
    }

    if (_txsVersion == txController.version) {
      return;
    }

    txs = widget.transactions;
    fxs = widget.txsFlags;

    _txsVersion = txController.version;

    tablePopulateData();
    sortableApplySorting();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ntx = txController.findNew(oldItems: oldWidget.transactions, newItems: widget.transactions);
      if (ntx != null) {
        scrollToTableNewRow(ntx);
      }
    });
  }

  List<Map<String, dynamic>> tablePopulateData() {
    tableData = <Map<String, dynamic>>[];

    for (final tx in txs) {
      final sourceSymbol = _cryptosController.getSymbol(tx.srId) ?? 'Unknown Coin';
      final resultSymbol = _cryptosController.getSymbol(tx.rrId) ?? 'Unknown Coin';

      tableData.add({
        'tx': tx,

        '_balanceSymbol': resultSymbol,
        '_sourceSymbol': sourceSymbol,
        '_resultSymbol': resultSymbol,
        '_rateSymbol': "$resultSymbol/$sourceSymbol",
      });
    }
    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    if (tableColumns.isEmpty) {
      tableColumns = [
        WidgetsTableColumn(label: Text('Date '), fixedWidth: 100, onSort: sortableSorters["timestamp"]),
        WidgetsTableColumn(label: Text('From '), onSort: sortableSorters["srAmount"]),
        WidgetsTableColumn(label: Text('To '), onSort: sortableSorters["rrAmount"]),
        WidgetsTableColumn(label: Text('Balance '), onSort: sortableSorters["balance"]),
        WidgetsTableColumn(label: Text('Rate '), onSort: sortableSorters["rate"]),
        WidgetsTableColumn(label: Text('Status '), fixedWidth: 70, onSort: sortableSorters["status"]),
      ];
    }
    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(Map<String, dynamic> row) {
    final tx = row['tx'] as TransactionsModel;

    return WidgetsTableRow(
      key: ValueKey(tx.uuid),
      onTap: () {
        TransactionsDialogsDetails.show(context, tx);
      },
      cells: [
        WidgetsWithTooltip(WidgetsTextSelectable(tx.timestampAsFormattedDate), tx.noteText, tx.meta['accent_color']),

        WidgetsTextSelectable(row['source'] ??= tx.isCapital ? 'Capital' : '${tx.srAmountText} ${row['_sourceSymbol']}'),

        WidgetsTextSelectable(row['result'] ??= tx.isCapital ? ' - ' : '${tx.rrAmountText} ${row['_resultSymbol']}'),

        WidgetsTextSelectable(row['balance'] ??= '${tx.balanceText} ${row['_balanceSymbol']}'),

        WidgetsTextSelectable(row['rate'] ??= tx.isCapital ? ' - ' : '${tx.rateText} ${row['_rateSymbol']}'),

        Row(
          key: Key("action-${tx.uuid}"),
          spacing: 6,
          children: [
            TransactionsWidgetsStatusText(tx.statusEnum, iconMode: true),
            TransactionsWidgetsButtonsAction(
              parentContext: context,
              tx: tx,
              cryptosController: _cryptosController,
              txController: txController,
              isTradable: fxsIsTradable(tx),
              isClosable: fxsIsClosable(tx),
              isDeletable: fxsIsDeletable(tx),
              isUpdatable: fxsIsUpdatable(tx),
              isRefundable: fxsIsRefundable(tx),
              isFinalizable: fxsIsFinalizable(tx),
              hasLeaf: fxsHasLeaf(tx),
              hasTradeableLeaf: fxsHasTradeableLeaf(tx),
              onAction: widget.onStatusChanged,
              maxVisible: 0,
            ),
          ],
        ),
      ],
    );
  }

  Widget tableBuild() {
    return WidgetsVirtualizedTable<Map<String, dynamic>>(
      vController: scrollToUtil.controller,
      data: tableData,
      rowBuilder: tableBuildRow,
      columnCount: tableColumns.length,
      lateRefresh: true,
      childBuilder: (rows, hController) => WidgetsTable(
        vController: scrollToUtil.controller,
        hController: hController,
        showCheckbox: false,
        sortColumnIndex: sortableColumnIndex,
        sortAscending: sortableAscending,
        empty: Center(
          child: Text("No transactions available", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
        ),
        columns: tableColumns,
        rows: rows,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return WidgetsPanel(child: tableBuild());
  }

  List<TransactionsModel> _processTx() {
    List<TransactionsModel> filtered;

    switch (_filterMode) {
      case 1:
        filtered = txs.where((t) => t.status == TransactionStatus.active.index).toList();
        break;

      case 2:
        filtered = txs.where((t) => t.status == TransactionStatus.partial.index).toList();
        break;

      case 3:
        filtered = txs.where((t) => t.status == TransactionStatus.inactive.index).toList();
        break;

      case 4:
        filtered = txs.where((t) => t.status == TransactionStatus.closed.index).toList();
        break;

      case 5:
        filtered = txs.where((t) => t.status == TransactionStatus.finalized.index).toList();
        break;

      default:
        filtered = txs;
    }

    return filtered;
  }
}
