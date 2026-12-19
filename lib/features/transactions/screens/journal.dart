import 'package:material_ui/material_ui.dart';

import '../../../core/locator.dart';
import '../../../core/scrollto.dart';
import '../../../mixins/scrollto_table.dart';
import '../../../mixins/sortable_table.dart';
import '../../../mixins/state.dart';
import '../../../mixins/table.dart';
import '../../../widgets/panel.dart';
import '../../../widgets/table/column.dart';
import '../../../widgets/table/row.dart';
import '../../../widgets/table/table.dart';
import '../../../widgets/virtualized/table.dart';
import '../../../widgets/text/selectable.dart';
import '../../../widgets/with_tooltip.dart';
import '../../cryptos/controller.dart';
import '../mixins/sortable_table.dart';
import '../widgets/buttons/action.dart';
import '../widgets/status_text.dart';
import '../dialogs/details.dart';
import '../model.dart';
import '../controller.dart';

class TransactionsJournalView extends StatefulWidget {
  final List<TransactionsModel> transactions;
  final int filterMode;
  final VoidCallback onStatusChanged;

  const TransactionsJournalView({super.key, required this.transactions, required this.filterMode, required this.onStatusChanged});

  @override
  State<TransactionsJournalView> createState() => _TransactionsJournalViewState();
}

class _TransactionsJournalViewState extends State<TransactionsJournalView>
    with
        MixinsState,
        MixinsTable<TransactionsJournalView, TransactionsModel>,
        AutomaticKeepAliveClientMixin,
        MixinsSortableTable<TransactionsJournalView, TransactionsModel>,
        MixinsScrollToTable<TransactionsJournalView, TransactionsModel>,
        TransactionsMixinsSortableTable<TransactionsJournalView, TransactionsModel> {
  late List<TransactionsModel> txs;

  int _filterMode = 0;
  int _txsVersion = 0;

  bool _shouldKeepAlive = true;

  @override
  String get sortableKey => "tx-group-journal";

  @override
  final scrollToUtil = CoreScrollTo('tx-group-offset-journal');

  @override
  bool get wantKeepAlive => _shouldKeepAlive;

  @override
  void initState() {
    super.initState();

    _filterMode = widget.filterMode;

    txController = CoreLocator.getit<TransactionsController>();
    crxController = CoreLocator.getit<CryptosController>();

    _txsVersion = txController.version;

    txs = List.of(widget.transactions);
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

    if (!mounted ||
        (_txsVersion == txController.version &&
            identical(oldWidget.transactions, widget.transactions) &&
            widget.filterMode == oldWidget.filterMode)) {
      return;
    }

    _filterMode = widget.filterMode;

    txs = List.of(widget.transactions);
    txs = _processTx();

    _txsVersion = txController.version;

    tablePopulateData();
    sortableApplySorting(pauseRefresh: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ntx = txController.findNew(oldItems: oldWidget.transactions, newItems: widget.transactions);
      if (ntx != null) {
        scrollToTableNewRow(ntx);
      }
    });
  }

  List<TransactionsModel> tablePopulateData() {
    tableData = txs;
    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    if (tableColumns.isEmpty) {
      tableColumns = [
        WidgetsTableColumn(label: const Text('Date '), fixedWidth: 100, onSort: sortableSorters["timestamp"]),
        WidgetsTableColumn(label: const Text('From '), onSort: sortableSorters["srAmount"]),
        WidgetsTableColumn(label: const Text('To '), onSort: sortableSorters["rrAmount"]),
        WidgetsTableColumn(label: const Text('Balance '), onSort: sortableSorters["balance"]),
        WidgetsTableColumn(label: const Text('Rate '), onSort: sortableSorters["rate"]),
        WidgetsTableColumn(label: const Text('Status '), fixedWidth: 70, onSort: sortableSorters["status"]),
      ];
    }
    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(TransactionsModel tx) {
    final sourceSymbol = crxController.getSymbol(tx.srId) ?? 'Unknown Coin';
    final resultSymbol = crxController.getSymbol(tx.rrId) ?? 'Unknown Coin';

    return WidgetsTableRow(
      key: ValueKey(tx.uuid),
      onTap: () {
        TransactionsDialogsDetails.show(context, tx);
      },
      cells: [
        WidgetsWithTooltip(WidgetsTextSelectable(tx.timestampAsFormattedDate), tx.noteText, tx.meta['accent_color']),

        WidgetsTextSelectable(tx.isCapital ? 'Capital' : '${tx.srAmountText} $sourceSymbol'),

        tx.isCapital ? const Text('-') : WidgetsTextSelectable('${tx.rrAmountText} $resultSymbol'),

        WidgetsTextSelectable('${tx.balanceText} $resultSymbol'),

        tx.isCapital ? const Text('-') : WidgetsTextSelectable('${tx.rateText} $resultSymbol/$sourceSymbol'),

        Row(
          key: Key("action-${tx.uuid}"),
          spacing: 6,
          children: [
            TransactionsWidgetsStatusText(tx.statusEnum, iconMode: true),
            TransactionsWidgetsButtonsAction(
              parentContext: context,
              tx: tx,
              cryptosController: crxController,
              txController: txController,
              isTradable: txController.isTradable(tx),
              isClosable: txController.isClosable(tx),
              isDeletable: txController.isDeletable(tx),
              isUpdatable: txController.isUpdatable(tx),
              isRefundable: txController.isRefundable(tx),
              isFinalizable: txController.isFinalizable(tx),
              hasLeaf: txController.hasLeaf(tx),
              hasTradeableLeaf: txController.hasTradeableLeaf(tx),
              onAction: widget.onStatusChanged,
              maxVisible: 0,
            ),
          ],
        ),
      ],
    );
  }

  Widget tableBuild() {
    return WidgetsVirtualizedTable<TransactionsModel>(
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
