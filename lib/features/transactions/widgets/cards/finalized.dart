//

import 'package:material_ui/material_ui.dart';

import '../../../../core/decimal.dart';
import '../../../../core/locator.dart';
import '../../../../mixins/selectable_table.dart';
import '../../../../mixins/sortable_table.dart';
import '../../../../mixins/state.dart';
import '../../../../mixins/table.dart';
import '../../../../widgets/buttons/action.dart';
import '../../../../widgets/header.dart';
import '../../../../widgets/panel.dart';
import '../../../../widgets/layouts/flexible_row.dart';
import '../../../../widgets/table/column.dart';
import '../../../../widgets/table/row.dart';
import '../../../../widgets/table/table.dart';
import '../../../../widgets/virtualized/table.dart';
import '../../../../widgets/text/selectable.dart';
import '../../../../widgets/with_tooltip.dart';

import '../../../cryptos/controller.dart';

import '../../dialogs/details.dart';
import '../../mixins/actions.dart';
import '../../mixins/sortable_table.dart';

import '../../controller.dart';
import '../../model.dart';

import '../buttons/action.dart';
import '../buttons/batch.dart';

import '../panel_item.dart';

class TransactionsWidgetsCardsFinalized extends StatefulWidget {
  final int id;

  final List<TransactionsModel> transactions;
  final ValueNotifier<List<String>> selectableGroup;

  final VoidCallback onStatusChanged;
  final VoidCallback onToggleChanged;

  final BuildContext parentContext;

  final ThemeData theme;

  final bool isOpen;

  final ScrollController scrollController;
  final double positionTop;

  const TransactionsWidgetsCardsFinalized({
    super.key,
    required this.parentContext,
    required this.theme,
    required this.id,
    required this.transactions,
    required this.onStatusChanged,
    required this.onToggleChanged,
    required this.isOpen,
    required this.scrollController,
    required this.selectableGroup,
    required this.positionTop,
  });

  @override
  State<TransactionsWidgetsCardsFinalized> createState() => _TransactionsWidgetsCardsFinalizedState();
}

class _TransactionsWidgetsCardsFinalizedState extends State<TransactionsWidgetsCardsFinalized>
    with
        MixinsState,
        MixinsTable<TransactionsWidgetsCardsFinalized, TransactionsModel>,
        MixinsSelectableTable<TransactionsWidgetsCardsFinalized, TransactionsModel>,
        MixinsSortableTable<TransactionsWidgetsCardsFinalized, TransactionsModel>,
        TransactionsMixinsSortableTable<TransactionsWidgetsCardsFinalized, TransactionsModel>,
        TransactionsMixinsActions {
  final Map<String, CoreDecimal> _capitalCache = {};

  List<String> _finalizedBalance = [];
  List<String> _finalizedCapital = [];

  bool? _hasCapital;

  bool _isOpen = true;
  int _txsVersion = 0;

  @override
  String get sortableKey => "tx-group-finalized-${widget.id}";

  @override
  String get selectableKey => "tx-group-finalized-${widget.id}";

  @override
  ValueNotifier<List<String>>? get selectableGroupRows => widget.selectableGroup;

  @override
  bool selectableIsValidKey(String key) {
    return txs.isEmpty ? false : txs.any((tx) => tx.uuid == key);
  }

  @override
  void initState() {
    super.initState();

    txController = CoreLocator.get<TransactionsController>();
    crxController = CoreLocator.get<CryptosController>();

    _txsVersion = txController.version;

    txs = List.of(widget.transactions);

    _isOpen = widget.isOpen;

    checkForClosable();
    checkForDeletable();
    checkForFinalizable();
    checkForRefundable();
    checkForUpdatable();

    selectableSyncWithGroup();
    _calculatePanelData();
    tablePopulateData();
    sortableApplySorting(pauseRefresh: true);

    _hasCapital = _finalizedCapital.isNotEmpty;
  }

  @override
  void didUpdateWidget(covariant TransactionsWidgetsCardsFinalized oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!mounted) {
      return;
    }

    if (oldWidget.isOpen != widget.isOpen) {
      _isOpen = widget.isOpen;
      if (_isOpen && tableData.isEmpty) {
        tablePopulateData();
        sortableApplySorting(pauseRefresh: true);
      }
      return;
    }

    if (_txsVersion == txController.version && identical(oldWidget.transactions, widget.transactions)) {
      return;
    }

    txs = List.of(widget.transactions);

    _txsVersion = txController.version;
    _hasCapital = null;

    checkForClosable();
    checkForDeletable();
    checkForFinalizable();
    checkForRefundable();
    checkForUpdatable();

    _capitalCache.clear();

    _calculatePanelData();
    tablePopulateData();
    sortableApplySorting(pauseRefresh: true);
  }

  List<TransactionsModel> tablePopulateData() {
    tableData = <TransactionsModel>[];

    if (_isOpen == false) {
      return tableData;
    }

    if (_hasCapital == null) {
      for (final tx in txs) {
        if (_hasCapital == null && txController.getTotalCapitalUsed(tx) > CoreDecimal.zero) {
          _hasCapital = true;
        }

        if (_hasCapital == true) break;
      }

      _hasCapital ??= false;
    }

    tableData = txs;
    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    if (_isOpen == false) {
      return tableColumns;
    }

    if (tableColumns.isEmpty) {
      tableColumns = [
        WidgetsTableColumn(label: const Text('Date '), fixedWidth: 120, onSort: sortableSorters["timestamp"]),
        WidgetsTableColumn(label: const Text('From '), onSort: sortableSorters["srAmount"]),
        WidgetsTableColumn(label: const Text('To '), onSort: sortableSorters["rrAmount"]),
        WidgetsTableColumn(label: const Text('F.Balance '), onSort: sortableSorters["balance"]),
        WidgetsTableColumn(label: const Text('Rate '), onSort: sortableSorters["rate"]),

        if (_hasCapital == true) WidgetsTableColumn(label: const Text('Capital Used '), onSort: sortableSorters["capital"]),

        WidgetsTableColumn(label: const Text('  '), fixedWidth: 50), // 50 is the minimum sane width table can handle.
      ];
    }

    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(TransactionsModel tx) {
    final capitalSymbol = sortableGetCapitalSymbol(tx);
    final capitalUsed = sortableGetCapitalUsed(tx);
    final sourceSymbol = crxController.getSymbol(tx.srId);
    final resultSymbol = crxController.getSymbol(tx.rrId);

    return WidgetsTableRow(
      key: ValueKey(tx.uuid),
      selected: selectableIsSelected(tx.uuid),
      onSelectChanged: (v) {
        selectableSetSelected(tx.uuid, v!, refresh: false);
        _calculatePanelData();
        setState(() {});
      },
      onTap: () {
        TransactionsDialogsDetails.show(context, tx);
      },
      cells: [
        WidgetsWithTooltip(WidgetsTextSelectable(tx.timestampAsFormattedDate), tx.noteText, tx.meta['accent_color']),

        WidgetsTextSelectable('${tx.srAmountText} $sourceSymbol'),

        WidgetsTextSelectable('${tx.rrAmountText} $resultSymbol'),

        WidgetsTextSelectable('${tx.balanceText} $resultSymbol'),

        WidgetsTextSelectable('${tx.rateText} $sourceSymbol/$resultSymbol'),

        if (_hasCapital == true)
          (capitalUsed == CoreDecimal.zero) ? const Text('-') : WidgetsTextSelectable("${capitalUsed.toStringFormatted()} $capitalSymbol"),

        TransactionsWidgetsButtonsAction(
          parentContext: context,
          key: Key("action-${tx.uuid}"),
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
    );
  }

  Widget tableBuild() {
    return SizedBox(
      width: double.infinity,
      height: tableCalculateHeight(),
      child: WidgetsVirtualizedTable<TransactionsModel>(
        vController: widget.scrollController,
        positionTop: widget.positionTop,
        data: tableData,
        rowBuilder: tableBuildRow,
        columnCount: tableBuildColumns().length,
        childBuilder: (rows, hController) => WidgetsTable(
          key: Key("table-finalized-${widget.id}"),
          isAllSelected: selectableHasSelectedRows,
          onSelectAll: selectableOnSelectAll(
            () => txs.where((tx) => tx.isFinalized).map((tx) => tx.uuid),
            onChanged: () {
              setState(() {
                _calculatePanelData();
              });
            },
          ),
          showCheckbox: true,
          hController: hController,
          sortColumnIndex: sortableColumnIndex,
          sortAscending: sortableAscending,
          columns: tableColumns,
          rows: rows,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WidgetsPanel(
      child: txs.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Column(spacing: 20, children: [_buildHeader(), if (_isOpen) tableBuild()]),
    );
  }

  Widget _buildHeader() {
    return WidgetsLayoutFlexibleRow(
      key: Key("header-${widget.id}"),
      left: (isNarrow, constraints) => [
        Padding(
          padding: EdgeInsets.only(top: 5),
          child: WidgetsHeader(
            key: Key("title-${widget.id}"),
            title: crxController.getSymbol(widget.id) ?? 'Unknown Coin',
            subtitle: 'Coin ID: ${widget.id}',
          ),
        ),
      ],
      middle: (isNarrow, constraints) => [
        TransactionsWidgetsPanelItem(title: "Total Finalized", subtitle: _finalizedBalance.isNotEmpty ? _finalizedBalance.join(" • ") : "-"),
        TransactionsWidgetsPanelItem(title: "Capital Used", subtitle: _finalizedCapital.isNotEmpty ? _finalizedCapital.join(" • ") : "-"),
      ],
      right: (isNarrow, constraints) => [
        TransactionsWidgetsButtonsBatch(
          parentContext: widget.parentContext,
          srid: 0,
          rrid: 0,
          txs: txs,
          selectedRows: selectableSelectedRows,
          isOpen: _isOpen,
          isDeletable: isDeletable,
          isClosable: isClosable,
          isFinalizable: isFinalizable,
          isRefundable: isRefundable,
          isUpdatable: isUpdatable,
          onToggleShow: _toggleShowAction,
        ),
      ],
    );
  }

  List<String> _populateCapital(List<String> txsIds) {
    final txsMap = txController.getIndexedMap();
    final data = {};
    final List<TransactionsModel> stxs = [];

    for (final uuid in txsIds) {
      final tx = txController.get(uuid);
      if (tx != null) {
        stxs.add(tx);
      }
    }

    for (final tx in stxs) {
      final ctx = tx.isRoot ? tx : txsMap[tx.rid];
      if (ctx == null) continue;

      final used = _capitalCache[tx.tid] ??= tx.isRoot
          ? tx.srAmount * ((tx.rrAmount.sign <= 0 || tx.balance >= tx.rrAmount) ? CoreDecimal.one : (tx.balance / tx.rrAmount))
          : txController.getTotalCapitalUsed(tx);

      data[ctx.srId] = (data[ctx.srId] ?? CoreDecimal.zero) + used;
    }

    List<String> result = [];
    for (final entry in data.entries) {
      if (entry.value <= CoreDecimal.zero) continue;
      final symbol = crxController.getSymbol(entry.key) ?? 'Unknown Coin';
      result.add("${entry.value.toStringFormatted()} $symbol");
    }

    return result;
  }

  List<String> _populateBalance(List<String> txsIds) {
    final data = {};
    final List<TransactionsModel> stxs = [];

    for (final uuid in txsIds) {
      final tx = txController.get(uuid);
      if (tx != null) {
        stxs.add(tx);
      }
    }

    for (final tx in stxs) {
      data[tx.rrId] = (data[tx.rrId] ?? CoreDecimal.zero) + tx.balance;
    }

    List<String> result = [];
    for (final entry in data.entries) {
      final symbol = crxController.getSymbol(entry.key) ?? 'Unknown Coin';
      result.add("${entry.value.toStringFormatted()} $symbol");
    }

    return result;
  }

  void _calculatePanelData() {
    if (txs.isEmpty) {
      return;
    }

    final stxs = [...txs];

    if (selectableHasSelectedRows()) {
      final selectedTxIds = selectableGetSelectedRows();
      stxs.retainWhere((tx) => selectedTxIds.contains(tx.uuid));
    }

    final List<String> uuids = stxs.map((tx) => tx.uuid).toList();

    _finalizedBalance = _populateBalance(uuids);
    _finalizedCapital = _populateCapital(uuids);
  }

  void _toggleShowAction(WidgetsButtonsActionState b) {
    setState(() {
      _isOpen = !_isOpen;
      states.set("tx-group-finalized-open-${widget.id}", _isOpen);
      if (_isOpen && tableData.isEmpty) {
        tablePopulateData();
        sortableApplySorting();
      }
    });

    widget.onToggleChanged.call();
  }
}
