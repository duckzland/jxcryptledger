//
import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/locator.dart';
import '../../../../core/math.dart';
import '../../../../core/utils.dart';
import '../../../../mixins/selectable_table.dart';
import '../../../../mixins/sortable_table.dart';
import '../../../../mixins/state.dart';
import '../../../../mixins/table.dart';
import '../../../../widgets/buttons/action.dart';
import '../../../../widgets/header.dart';
import '../../../../widgets/panel.dart';
import '../../../../widgets/table/column.dart';
import '../../../../widgets/table/row.dart';
import '../../../../widgets/table/table.dart';
import '../../../../widgets/virtualized/table.dart';
import '../../../../widgets/text/selectable.dart';
import '../../../../widgets/with_tooltip.dart';

import '../../../cryptos/controller.dart';

import '../../dialogs/details.dart';
import '../../mixins/actions.dart';
import '../../mixins/flags.dart';
import '../../mixins/sortable_table.dart';

import '../../controller.dart';
import '../../calculations.dart';
import '../../model.dart';

import '../buttons/action.dart';
import '../buttons/batch.dart';

import '../panel_item.dart';

class TransactionsWidgetsCardsFinalized extends StatefulWidget {
  final int id;

  final List<TransactionsModel> transactions;
  final Map<String, Map<TransactionsFlagsType, bool>> txsFlags;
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
    required this.txsFlags,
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
        MixinsTable<TransactionsWidgetsCardsFinalized>,
        MixinsSelectableTable<TransactionsWidgetsCardsFinalized>,
        MixinsSortableTable<TransactionsWidgetsCardsFinalized>,
        TransactionsMixinsSortableTable<TransactionsWidgetsCardsFinalized>,
        TransactionsMixinsActions,
        TransactionsMixinsFlags {
  final TransactionCalculation _calc = TransactionCalculation();
  final Map<String, Decimal> _capitalCache = {};

  CryptosController get _cryptosController => CoreLocator.getit<CryptosController>();

  List<String> _finalizedBalance = [];
  List<String> _finalizedCapital = [];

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

    txController = CoreLocator.getit<TransactionsController>();
    _txsVersion = txController.version;

    txs = widget.transactions;
    fxs = widget.txsFlags;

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
        sortableApplySorting();
      }
      return;
    }

    if (_txsVersion == txController.version || identical(oldWidget.transactions, widget.transactions)) {
      return;
    }

    txs = widget.transactions;
    fxs = widget.txsFlags;

    _txsVersion = txController.version;

    checkForClosable();
    checkForDeletable();
    checkForFinalizable();
    checkForRefundable();
    checkForUpdatable();

    _capitalCache.clear();

    _calculatePanelData();
    tablePopulateData();
    sortableApplySorting();
  }

  List<Map<String, dynamic>> tablePopulateData() {
    tableData = <Map<String, dynamic>>[];

    if (_isOpen == false) {
      return tableData;
    }

    for (final tx in txs) {
      final sourceCoinSymbol = _cryptosController.getSymbol(tx.srId);
      final resultCoinSymbol = _cryptosController.getSymbol(tx.rrId);

      tableData.add({
        'tx': tx,
        '_exchangedRateValue': tx.rate.toDouble(),
        '_sourceSymbol': sourceCoinSymbol,
        '_resultSymbol': resultCoinSymbol,
      });
    }

    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    if (_isOpen == false) {
      return tableColumns;
    }

    if (tableColumns.isEmpty) {
      tableColumns = [
        WidgetsTableColumn(label: Text('Date '), fixedWidth: 120, onSort: sortableSorters["timestamp"]),
        WidgetsTableColumn(label: Text('From '), onSort: sortableSorters["srAmount"]),
        WidgetsTableColumn(label: Text('To '), onSort: sortableSorters["rrAmount"]),
        WidgetsTableColumn(label: Text('Balance '), onSort: sortableSorters["balance"]),
        WidgetsTableColumn(label: Text('Rate '), onSort: sortableSorters["rate"]),
        WidgetsTableColumn(label: Text('Capital Used '), onSort: sortableSorters["capital"]),
        WidgetsTableColumn(label: Text('  '), fixedWidth: 50), // 50 is the minimum sane width table can handle.
      ];
    }

    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(Map<String, dynamic> row) {
    final tx = row['tx'] as TransactionsModel;

    return WidgetsTableRow(
      key: ValueKey(tx.uuid),
      selected: selectableIsSelected(tx.uuid),
      onSelectChanged: (v) {
        selectableSetSelected(tx.uuid, v!);
        _calculatePanelData();
      },
      onTap: () {
        TransactionsDialogsDetails.show(context, tx);
      },
      cells: [
        WidgetsWithTooltip(WidgetsTextSelectable(row['date'] ??= tx.timestampAsFormattedDate), tx.noteText, tx.meta['accent_color']),

        WidgetsTextSelectable(row['from'] ??= '${tx.srAmountText} ${row['_sourceSymbol']}'),

        WidgetsTextSelectable(row['to'] ??= '${tx.rrAmountText} ${row['_resultSymbol']}'),

        WidgetsTextSelectable(row['balance'] ??= '${tx.balanceText} ${row['_resultSymbol']}'),

        WidgetsTextSelectable(row['rate'] ??= '${tx.rateText} ${row['_sourceSymbol']}/${row['_resultSymbol']}'),

        WidgetsTextSelectable(row['capital'] ??= _populateCapital([tx.uuid]).firstOrNull ?? '-'),

        TransactionsWidgetsButtonsAction(
          parentContext: context,
          key: Key("action-${tx.uuid}"),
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
    );
  }

  Widget tableBuild() {
    return SizedBox(
      width: double.infinity,
      height: tableCalculateHeight(),
      child: WidgetsVirtualizedTable<Map<String, dynamic>>(
        vController: widget.scrollController,
        positionTop: widget.positionTop,
        data: tableData,
        rowBuilder: tableBuildRow,
        columnCount: tableBuildColumns().length,
        childBuilder: (rows, hController) => WidgetsTable(
          key: Key("table-finalized-${widget.id}"),
          isAllSelected: selectableIsAllSelected(() => txs.where((tx) => tx.isFinalized).map((tx) => tx.uuid)),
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
          ? Center(child: CircularProgressIndicator())
          : Column(spacing: 20, children: [_buildHeader(), if (_isOpen) tableBuild()]),
    );
  }

  Widget _buildHeader() {
    final title = Padding(
      padding: EdgeInsets.only(top: 5),
      child: WidgetsHeader(
        key: Key("title-${widget.id}"),
        title: _cryptosController.getSymbol(widget.id) ?? 'Unknown Coin',
        subtitle: 'Coin ID: ${widget.id}',
      ),
    );

    final actions = TransactionsWidgetsButtonsBatch(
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
    );

    return LayoutBuilder(
      key: Key("header-${widget.id}"),
      builder: (context, constraints) {
        if (constraints.maxWidth > 560) {
          return Row(
            spacing: 20,
            children: [
              title,
              Expanded(child: _buildPanels()),
              actions,
            ],
          );
        } else {
          return Column(
            spacing: 10,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                height: 42,
                child: CustomScrollView(
                  scrollDirection: Axis.horizontal,
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        spacing: 20,
                        children: [
                          title,
                          Expanded(flex: 2, child: SizedBox(width: 30)),
                          actions,
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              _buildPanels(),
            ],
          );
        }
      },
    );
  }

  Widget _buildPanels() {
    return SizedBox(
      height: 38,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return CustomScrollView(
            scrollDirection: Axis.horizontal,
            scrollBehavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: Row(
                    key: Key("panels-${widget.id}"),
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    spacing: 16,
                    children: [
                      TransactionsWidgetsPanelItem(title: "Total Finalized", subtitle: _finalizedBalance.join(" • ")),
                      TransactionsWidgetsPanelItem(title: "Capital Used", subtitle: _finalizedCapital.join(" • ")),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<String> _populateCapital(List<String> txsIds) {
    final txsMap = txController.getIndexedMap();
    final txsByParent = txController.getIndexedParentMap();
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
          ? Math.multiply(tx.srAmount, tx.balance >= tx.rrAmount ? Decimal.one : Math.divide(tx.balance, tx.rrAmount))
          : _calc.totalCapitalUsed(tx, txsMap: txsMap, txsByParent: txsByParent);

      data[ctx.srId] = Math.add(data[ctx.srId] ?? Decimal.zero, used);
    }

    List<String> result = [];
    for (final entry in data.entries) {
      if (entry.value <= Decimal.zero) continue;
      final symbol = _cryptosController.getSymbol(entry.key) ?? 'Unknown Coin';
      result.add("${Utils.formatSmartDecimal(entry.value)} $symbol");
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
      data[tx.rrId] = Math.add(data[tx.rrId] ?? Decimal.zero, tx.balance);
    }

    List<String> result = [];
    for (final entry in data.entries) {
      final symbol = _cryptosController.getSymbol(entry.key) ?? 'Unknown Coin';
      result.add("${Utils.formatSmartDecimal(entry.value)} $symbol");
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
