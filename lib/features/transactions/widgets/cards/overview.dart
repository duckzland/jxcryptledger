import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/locator.dart';
import '../../../../core/math.dart';
import '../../../../core/utils.dart';

import '../../../../mixins/actionable.dart';
import '../../../../mixins/rateable.dart';
import '../../../../mixins/selectable_table.dart';
import '../../../../mixins/sortable_table.dart';
import '../../../../mixins/state.dart';
import '../../../../mixins/table.dart';

import '../../../../widgets/buttons/action.dart';
import '../../../../widgets/table/column.dart';
import '../../../../widgets/table/row.dart';
import '../../../../widgets/table/table.dart';
import '../../../../widgets/text/balance.dart';
import '../../../../widgets/text/selectable.dart';
import '../../../../widgets/virtualized/table.dart';
import '../../../../widgets/with_tooltip.dart';
import '../../../../widgets/header.dart';
import '../../../../widgets/panel.dart';

import '../../../cryptos/controller.dart';
import '../../dialogs/details.dart';
import '../../calculations.dart';
import '../../controller.dart';

import '../../mixins/actions.dart';
import '../../mixins/flags.dart';
import '../../mixins/sortable_table.dart';

import '../../model.dart';

import '../buttons/batch.dart';
import '../buttons/action.dart';

import '../panel_item.dart';
import '../status_text.dart';

class TransactionsWidgetsCardsOverview extends StatefulWidget {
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

  const TransactionsWidgetsCardsOverview({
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
  State<TransactionsWidgetsCardsOverview> createState() => _TransactionsWidgetsCardsOverviewState();
}

class _TransactionsWidgetsCardsOverviewState extends State<TransactionsWidgetsCardsOverview>
    with
        MixinsActionable,
        MixinsState,
        MixinsTable<TransactionsWidgetsCardsOverview>,
        MixinsSelectableTable<TransactionsWidgetsCardsOverview>,
        MixinsSortableTable<TransactionsWidgetsCardsOverview>,
        MixinsRateable<TransactionsWidgetsCardsOverview>,
        TransactionsMixinsSortableTable<TransactionsWidgetsCardsOverview>,
        TransactionsMixinsActions,
        TransactionsMixinsFlags {
  final TransactionCalculation _calc = TransactionCalculation();
  final Map<String, Decimal> _capitalCache = {};
  final Map<String, Decimal> _compoundCache = {};

  late String _resultSymbol;

  Decimal _totalGain = Decimal.zero;
  Decimal _currentHolding = Decimal.zero;
  Decimal _currentUsd = Decimal.zero;
  Decimal _finalizedBalance = Decimal.zero;

  bool _isOpen = true;
  bool _isCompound = false;

  int _txsVersion = 0;

  CryptosController get _cryptosController => CoreLocator.getit<CryptosController>();

  @override
  String get sortableKey => "tx-group-overview-${widget.id}";

  @override
  String get selectableKey => "tx-group-overview-${widget.id}";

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
    _isOpen = widget.isOpen;

    txs = widget.transactions;
    fxs = widget.txsFlags;

    _resultSymbol = _cryptosController.getSymbol(widget.id) ?? 'Unknown Coin';

    rateableIsTemporary = false;
    rateableWithField = false;
    rateableSource = widget.id;
    rateableTarget = 825;
    rateableGetRate(refresh: false, silent: true);

    checkForClosable();
    checkForDeletable();
    checkForFinalizable();
    checkForRefundable();
    checkForUpdatable();

    selectableSyncWithGroup();
    _calculateProfitLoss();
    tablePopulateData();
    sortableApplySorting(pauseRefresh: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      rateableGetRate(refresh: false, silent: true);
    });
  }

  @override
  void didUpdateWidget(covariant TransactionsWidgetsCardsOverview oldWidget) {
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

    rateableGetRate(refresh: false, silent: true);

    _capitalCache.clear();
    _compoundCache.clear();

    _calculateProfitLoss();
    tablePopulateData();
    sortableApplySorting();
  }

  @override
  void rateableUpdateRate() {
    rateableGetRate(refresh: false, silent: true);
  }

  @override
  void rateableGetCallback(bool hasNewRate) {
    if (hasNewRate) {
      _calculateProfitLoss();
      tablePopulateData();
      sortableApplySorting();
    }
  }

  List<Map<String, dynamic>> tablePopulateData() {
    tableData = <Map<String, dynamic>>[];

    if (_isOpen == false) {
      return tableData;
    }

    final txsMap = txController.getIndexedMap();
    final txsByParent = txController.getIndexedParentMap();
    final txsByRoot = txController.getIndexedRootMap();

    for (final tx in txs) {
      final sourceCoinSymbol = _cryptosController.getSymbol(tx.srId);
      final usdValue = Math.multiply(tx.balance, rateableValue ?? Decimal.zero);
      final capitalUsed = _capitalCache[tx.tid] ??= _calc.totalCapitalUsed(tx, txsMap: txsMap, txsByParent: txsByParent);
      final root = tx.isRoot ? tx : txController.getRoot(tx);
      final rootSymbol = _cryptosController.getSymbol(root?.srId ?? 0);
      final compoundedGain = _compoundCache[tx.tid] ??= _calc.totalCompoundedProfitLoss(tx, txsMap: txsByRoot[tx.rid] ?? txsMap);
      final gainLevel = compoundedGain > Decimal.zero ? (compoundedGain == Decimal.zero ? 0.0 : 1.0) : -1.0;

      tableData.add({
        'usdRaw': usdValue == Decimal.zero ? null : usdValue,
        'capitalRaw': capitalUsed == Decimal.zero ? null : capitalUsed,
        'compoundRaw': compoundedGain == Decimal.zero ? null : compoundedGain,
        'gainLevel': gainLevel,
        'tx': tx,

        '_usd': usdValue.toDouble(),
        '_capitalUsed': capitalUsed.toDouble(),
        '_capitalSymbol': rootSymbol,
        '_sourceSymbol': sourceCoinSymbol,
        '_compound': compoundedGain.toDouble(),
      });
    }

    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    tableColumns = [
      WidgetsTableColumn(label: Text('Date '), fixedWidth: 100, onSort: sortableSorters["timestamp"]),
      WidgetsTableColumn(label: Text('From '), onSort: sortableSorters["srAmount"]),
      WidgetsTableColumn(
        label: WidgetsHeader(title: 'To ', subtitle: _resultSymbol),

        onSort: sortableSorters["rrAmount"],
      ),
      WidgetsTableColumn(
        label: WidgetsHeader(title: 'Balance ', subtitle: _resultSymbol),

        onSort: sortableSorters["balance"],
      ),
      WidgetsTableColumn(
        label: WidgetsHeader(title: 'Balance ', subtitle: 'USDT'),

        onSort: sortableSorters["balance"],
      ),
      WidgetsTableColumn(label: Text('Exchanged Rate '), onSort: sortableSorters["rate"]),
      WidgetsTableColumn(
        label: WidgetsHeader(title: 'Capital Used '),
        onSort: sortableSorters["capital"],
      ),
      if (_isCompound)
        WidgetsTableColumn(
          label: WidgetsHeader(title: 'Co. Gain ', subtitle: _resultSymbol),
          onSort: sortableSorters["compound"],
        ),
      WidgetsTableColumn(label: Text('Status '), fixedWidth: 70, onSort: sortableSorters["status"]),
    ];

    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(Map<String, dynamic> row) {
    final tx = row['tx'] as TransactionsModel;
    final canSelect = tx.isActive || tx.isPartial;

    return WidgetsTableRow(
      key: ValueKey(tx.uuid),
      selected: canSelect ? selectableIsSelected(tx.uuid) : false,
      onSelectChanged: canSelect
          ? (v) {
              selectableSetSelected(tx.uuid, v!);
              _calculateProfitLoss();
            }
          : null,
      onTap: () {
        TransactionsDialogsDetails.show(context, tx);
      },
      cells: [
        WidgetsWithTooltip(WidgetsTextSelectable(tx.timestampAsFormattedDate), tx.noteText, tx.meta['accent_color']),

        WidgetsTextSelectable(row['source'] ??= tx.isCapital ? 'Capital' : '${tx.srAmountText} ${row['_sourceSymbol']}'),

        WidgetsTextSelectable(tx.rrAmountText),

        WidgetsTextSelectable(tx.balanceText),

        WidgetsTextSelectable(row['usd'] ??= row['usdRaw'] == null ? '-' : Utils.formatSmartDecimal(row['usdRaw'], limitDecimals: 2)),

        WidgetsTextSelectable(row['rate'] ??= tx.isCapital ? ' - ' : '${tx.rateText} $_resultSymbol/${row['_sourceSymbol']}'),

        WidgetsTextSelectable(
          row['capital'] ??= row['capitalRaw'] == null ? ' - ' : "${Utils.formatSmartDecimal(row['capitalRaw'])} ${row['_capitalSymbol']}",
        ),

        if (_isCompound)
          WidgetsTextBalance(
            text: row['compound'] ??= row['compoundRaw'] == null ? '-' : Utils.formatSmartDecimal(row['compoundRaw']),
            value: row['gainLevel'],
            hidePrefix: true,
          ),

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
          key: Key("table-overview-${widget.id}"),
          isAllSelected: selectableIsAllSelected(() => txs.where((tx) => tx.isActive || tx.isPartial).map((tx) => tx.uuid)),
          onSelectAll: selectableOnSelectAll(
            () => txs.where((tx) => tx.isActive || tx.isPartial).map((tx) => tx.uuid),
            onChanged: () {
              setState(() {
                _calculateProfitLoss();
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
      rrid: widget.id,
      rate: Decimal.fromInt(-1),
      txs: txs,
      linkableKey: "overview-screen",
      balance: _currentHolding,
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
    List<TransactionsWidgetsPanelItem> panels = [];

    if (_currentHolding > Decimal.zero) {
      panels.add(
        TransactionsWidgetsPanelItem(title: "Total Balance", subtitle: "${Utils.formatSmartDecimal(_currentHolding)} $_resultSymbol"),
      );
    }

    if (_currentUsd > Decimal.zero && _resultSymbol != "USDT") {
      panels.add(
        TransactionsWidgetsPanelItem(title: "Current Value", subtitle: "${Utils.formatSmartDecimal(_currentUsd, limitDecimals: 2)} USDT"),
      );
    }

    if (_finalizedBalance > Decimal.zero) {
      panels.add(
        TransactionsWidgetsPanelItem(title: "Total Finalized", subtitle: "${Utils.formatSmartDecimal(_finalizedBalance)} $_resultSymbol"),
      );
    }

    if (_totalGain != Decimal.zero) {
      panels.add(
        TransactionsWidgetsPanelItem(
          title: 'Total Gain',
          subtitle: "${Utils.formatSmartDecimal(_totalGain)} $_resultSymbol",
          value: _totalGain.toDouble(),
        ),
      );
    }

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
                    children: panels,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _calculateProfitLoss() {
    if (txs.isEmpty) {
      return;
    }

    final hasSelection = selectableHasSelectedRows();
    final selectedTxIds = hasSelection ? selectableGetSelectedRows() : null;
    final txsMap = txController.getIndexedMap();

    final stxs = txs.where((tx) {
      if (!(tx.isActive || tx.isPartial || tx.isFinalized)) return false;
      if (hasSelection && !selectedTxIds!.contains(tx.uuid)) return false;
      return true;
    }).toList();

    _currentHolding = _calc.totalActiveBalance(stxs);
    _finalizedBalance = _calc.totalFinalizedBalance(stxs);
    _currentUsd = Math.multiply(_currentHolding, rateableValue ?? Decimal.zero);
    _totalGain = Decimal.zero;
    _isCompound = false;

    for (final tx in stxs) {
      if (tx.isFinalized) continue;
      final gain = _compoundCache[tx.tid] ??= _calc.totalCompoundedProfitLoss(tx, txsMap: txsMap);
      if (gain != Decimal.zero) {
        _totalGain = Math.add(_totalGain, gain);
        _isCompound = true;
      }
    }
  }

  void _toggleShowAction(WidgetsButtonsActionState b) {
    setState(() {
      _isOpen = !_isOpen;
      states.set("tx-group-overview-open-${widget.id}", _isOpen);
      if (_isOpen && tableData.isEmpty) {
        tablePopulateData();
        sortableApplySorting();
      }
    });

    widget.onToggleChanged.call();
  }
}
