import 'package:material_ui/material_ui.dart';

import '../../../../core/decimal.dart';
import '../../../../core/locator.dart';
import '../../../../core/utils.dart';

import '../../../../mixins/actionable.dart';
import '../../../../mixins/rateable.dart';
import '../../../../mixins/selectable_table.dart';
import '../../../../mixins/sortable_table.dart';
import '../../../../mixins/state.dart';
import '../../../../mixins/table.dart';

import '../../../../widgets/buttons/action.dart';
import '../../../../widgets/layouts/flexible_row.dart';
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
  final Map<String, CoreDecimal> _capitalCache = {};
  final Map<String, CoreDecimal> _compoundCache = {};

  late String _resultSymbol;

  CoreDecimal _totalGain = CoreDecimal.zero;
  CoreDecimal _currentHolding = CoreDecimal.zero;
  CoreDecimal _currentUsd = CoreDecimal.zero;
  CoreDecimal _finalizedBalance = CoreDecimal.zero;
  CoreDecimal _acquiredAmount = CoreDecimal.zero;

  bool _isOpen = true;
  bool _isCompound = false;
  bool _hasCapital = false;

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

    if (_txsVersion == txController.version && identical(oldWidget.transactions, widget.transactions)) {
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
      final usdValue = (tx.balance * (rateableValue ?? CoreDecimal.zero));
      final capitalUsed = _capitalCache[tx.tid] ??= _calc.totalCapitalUsed(tx, txsMap: txsMap, txsByParent: txsByParent);
      final root = tx.isRoot ? tx : txController.getRoot(tx);
      final rootSymbol = _cryptosController.getSymbol(root?.srId ?? 0);
      final compoundedGain = _compoundCache[tx.tid] ??= _calc.totalCompoundedProfitLoss(tx, txsMap: txsByRoot[tx.rid] ?? txsMap);
      final gainLevel = compoundedGain > CoreDecimal.zero ? (compoundedGain == CoreDecimal.zero ? 0.0 : 1.0) : -1.0;

      if (!_hasCapital) {
        _hasCapital = capitalUsed > CoreDecimal.zero;
      }

      tableData.add({
        'usdRaw': usdValue == CoreDecimal.zero ? null : usdValue,
        'capitalRaw': capitalUsed == CoreDecimal.zero ? null : capitalUsed,
        'compoundRaw': compoundedGain == CoreDecimal.zero ? null : compoundedGain,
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

      if (_hasCapital)
        WidgetsTableColumn(
          label: WidgetsHeader(title: 'Capital Used '),
          onSort: sortableSorters["capital"],
        ),

      if (_isCompound)
        WidgetsTableColumn(
          label: WidgetsHeader(title: 'Gain ', subtitle: _resultSymbol),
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

        WidgetsTextSelectable(
          row['usd'] ??= row['usdRaw'] == null ? '-' : CoreUtils.formatSmartDecimal(row['usdRaw'], limitCoreDecimals: 2),
        ),

        WidgetsTextSelectable(row['rate'] ??= tx.isCapital ? ' - ' : '${tx.rateText} $_resultSymbol/${row['_sourceSymbol']}'),

        if (_hasCapital)
          WidgetsTextSelectable(
            row['capital'] ??= row['capitalRaw'] == null
                ? ' - '
                : "${CoreUtils.formatSmartDecimal(row['capitalRaw'])} ${row['_capitalSymbol']}",
          ),

        if (_isCompound)
          WidgetsTextBalance(
            text: row['compound'] ??= row['compoundRaw'] == null ? '-' : CoreUtils.formatSmartDecimal(row['compoundRaw']),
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
    return WidgetsLayoutFlexibleRow(
      key: Key("header-${widget.id}"),
      left: (isNarrow, constraints) => [
        Padding(
          padding: EdgeInsets.only(top: 5),
          child: WidgetsHeader(
            key: Key("title-${widget.id}"),
            title: _cryptosController.getSymbol(widget.id) ?? 'Unknown Coin',
            subtitle: 'Coin ID: ${widget.id}',
          ),
        ),
      ],
      middle: (isNarrow, constraints) => [
        TransactionsWidgetsPanelItem(title: "Total Acquired", subtitle: "${CoreUtils.formatSmartDecimal(_acquiredAmount)} $_resultSymbol"),

        TransactionsWidgetsPanelItem(title: "Total Balance", subtitle: "${CoreUtils.formatSmartDecimal(_currentHolding)} $_resultSymbol"),

        if (_currentUsd > CoreDecimal.zero && _resultSymbol != "USDT")
          TransactionsWidgetsPanelItem(
            title: "Current Value",
            subtitle: "${CoreUtils.formatSmartDecimal(_currentUsd, limitCoreDecimals: 2)} USDT",
          ),

        if (_finalizedBalance > CoreDecimal.zero)
          TransactionsWidgetsPanelItem(
            title: "Total Finalized",
            subtitle: "${CoreUtils.formatSmartDecimal(_finalizedBalance)} $_resultSymbol",
          ),

        if (_totalGain != CoreDecimal.zero)
          TransactionsWidgetsPanelItem(
            title: 'Total Gain',
            subtitle: "${CoreUtils.formatSmartDecimal(_totalGain)} $_resultSymbol",
            value: _totalGain.toDouble(),
          ),
      ],
      right: (isNarrow, constraints) => [
        TransactionsWidgetsButtonsBatch(
          parentContext: widget.parentContext,
          srid: 0,
          rrid: widget.id,
          rate: CoreDecimal.fromInt(-1),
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
        ),
      ],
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
      if (hasSelection && !selectedTxIds!.contains(tx.uuid)) return false;
      return true;
    }).toList();

    final atxs = stxs.where((tx) {
      if (!(tx.isActive || tx.isPartial || tx.isFinalized)) return false;
      if (hasSelection && !selectedTxIds!.contains(tx.uuid)) return false;
      return true;
    }).toList();

    _acquiredAmount = _calc.totalAquiredAmount(stxs);
    _currentHolding = _calc.totalActiveBalance(atxs);
    _finalizedBalance = _calc.totalFinalizedBalance(atxs);
    _currentUsd = (_currentHolding * (rateableValue ?? CoreDecimal.zero));
    _totalGain = CoreDecimal.zero;
    _isCompound = false;

    for (final tx in stxs) {
      if (tx.isFinalized) continue;
      final gain = _compoundCache[tx.tid] ??= _calc.totalCompoundedProfitLoss(tx, txsMap: txsMap);
      if (gain != CoreDecimal.zero) {
        _totalGain = (_totalGain + gain);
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
