import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/math.dart';
import '../../../../core/utils.dart';
import '../../../../core/locator.dart';

import '../../../../mixins/actionable.dart';
import '../../../../mixins/rateable.dart';
import '../../../../mixins/selectable_table.dart';
import '../../../../mixins/sortable_table.dart';
import '../../../../mixins/state.dart';
import '../../../../mixins/table.dart';

import '../../../../widgets/buttons/action.dart';
import '../../../../widgets/fields/amount.dart';
import '../../../../widgets/table/column.dart';
import '../../../../widgets/table/row.dart';
import '../../../../widgets/table/table.dart';
import '../../../../widgets/virtualized/table.dart';
import '../../../../widgets/text/selectable.dart';
import '../../../../widgets/text/balance.dart';
import '../../../../widgets/with_tooltip.dart';
import '../../../../widgets/header.dart';
import '../../../../widgets/panel.dart';

import '../../../cryptos/controller.dart';
import '../../dialogs/details.dart';

import '../../mixins/actions.dart';
import '../../mixins/flags.dart';
import '../../mixins/sortable_table.dart';

import '../../calculations.dart';
import '../../controller.dart';
import '../../model.dart';

import '../buttons/batch.dart';
import '../buttons/action.dart';

import '../panel_item.dart';
import '../status_text.dart';

class TransactionsWidgetsCardsActive extends StatefulWidget {
  final int srid;
  final int rrid;

  final List<TransactionsModel> transactions;
  final Map<String, Map<TransactionsFlagsType, bool>> txsFlags;
  final ValueNotifier<List<String>> selectableGroup;

  final VoidCallback onStatusChanged;
  final VoidCallback onToggleChanged;

  final BuildContext parentContext;

  final ThemeData theme;

  final bool isOpen;

  final ScrollController vController;
  final double positionTop;

  const TransactionsWidgetsCardsActive({
    super.key,
    required this.parentContext,
    required this.theme,
    required this.srid,
    required this.rrid,
    required this.transactions,
    required this.onStatusChanged,
    required this.onToggleChanged,
    required this.isOpen,
    required this.txsFlags,
    required this.vController,
    required this.selectableGroup,
    required this.positionTop,
  });

  @override
  State<TransactionsWidgetsCardsActive> createState() => _TransactionsWidgetsCardsActiveState();
}

class _TransactionsWidgetsCardsActiveState extends State<TransactionsWidgetsCardsActive>
    with
        MixinsActionable,
        MixinsState,
        MixinsTable<TransactionsWidgetsCardsActive>,
        MixinsSelectableTable<TransactionsWidgetsCardsActive>,
        MixinsSortableTable<TransactionsWidgetsCardsActive>,
        MixinsRateable<TransactionsWidgetsCardsActive>,
        TransactionsMixinsSortableTable<TransactionsWidgetsCardsActive>,
        TransactionsMixinsActions,
        TransactionsMixinsFlags {
  final _calc = TransactionCalculation();
  final Map<String, Decimal> _capitalCache = {};
  final Map<String, Decimal> _compoundCache = {};

  late String _sourceSymbol;
  late String _resultSymbol;

  late final CryptosController _cryptosController;

  Decimal _currentRate = Decimal.zero;
  Decimal _averageRate = Decimal.zero;
  Decimal _totalSourceBalance = Decimal.zero;
  Decimal _totalBalance = Decimal.zero;
  Decimal _totalPL = Decimal.zero;
  Decimal _totalProfit = Decimal.zero;
  Decimal _totalLoss = Decimal.zero;
  Decimal _totalGain = Decimal.zero;
  Decimal _plPercentage = Decimal.zero;
  Decimal _totalCapital = Decimal.zero;
  Decimal _totalCapitalUsed = Decimal.zero;
  Decimal? _customRate;

  bool _isReversed = false;
  bool _isOpen = true;
  bool _isCompound = false;

  int _txsVersion = 0;

  Timer? _debounce;

  Decimal? get effectiveMarketRate {
    final m = rateableValue;
    if (m == null) return null;

    return _isReversed ? (m == Decimal.zero ? null : Math.divide(Decimal.one, m)) : m;
  }

  Decimal? get nonReversedEffectiveRate {
    final c = _customRate;
    if (c != null) {
      return _isReversed ? Math.divide(Decimal.one, c) : c;
    }

    final m = rateableValue;
    if (m != null) {
      return m;
    }

    return _calc.averageExchangedRate(txs, reverse: false);
  }

  bool get isCapital => (widget.srid == widget.rrid);
  String get cardKey => "tx-group-active-${widget.srid}-${widget.rrid}";

  @override
  String get sortableKey => cardKey;

  @override
  String get selectableKey => cardKey;

  @override
  ValueNotifier<List<String>>? get selectableGroupRows => widget.selectableGroup;

  @override
  bool selectableIsValidKey(String key) {
    return txs.isEmpty ? false : txs.any((tx) => tx.uuid == key);
  }

  @override
  void initState() {
    super.initState();

    rateableIsTemporary = false;
    rateableSource = widget.srid;
    rateableTarget = widget.rrid;
    rateableGetRate(refresh: false, silent: true);

    _isOpen = widget.isOpen;
    _customRate = states.get("[np]-$cardKey-custom-rate", defaultValue: null);
    _isReversed = states.get("[np]-$cardKey-is-reversed", defaultValue: false);

    txs = widget.transactions;
    fxs = widget.txsFlags;

    txController = CoreLocator.getit<TransactionsController>();

    _txsVersion = txController.version;

    _cryptosController = CoreLocator.getit<CryptosController>();
    _sourceSymbol = _cryptosController.getSymbol(widget.srid) ?? 'Unknown Coin';
    _resultSymbol = _cryptosController.getSymbol(widget.rrid) ?? 'Unknown Coin';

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
  void dispose() {
    _debounce?.cancel();
    _debounce = null;
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TransactionsWidgetsCardsActive oldWidget) {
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
    bool newRate = hasNewRate;
    if (rateableStateUpdater != null) {
      _setCustomRate(rateableValue);
    } else {
      if (_customRate != null) {
        newRate = true;
        rateableValue = _customRate;
      }
    }

    rateableDefaultHelper = _averageRate.toStringAsFixed(8);

    if (newRate) {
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

    final currentRate = _customRate ?? effectiveMarketRate ?? Decimal.zero;
    final hasRate = currentRate != Decimal.zero;
    final txsMap = txController.getIndexedMap();
    final txsByParent = txController.getIndexedParentMap();
    final txsByRoot = txController.getIndexedRootMap();

    for (final tx in txs) {
      final branchMap = txsByRoot[tx.rid] ?? txsMap;
      final capitalUsed = _capitalCache[tx.tid] ??= _calc.totalCapitalUsed(
        tx,
        txsMap: branchMap.isEmpty ? txsMap : branchMap,
        txsByParent: txsByParent,
      );

      Decimal rowRate = currentRate;
      Decimal currentValue = Decimal.zero;
      Decimal profitLoss = Decimal.zero;
      Decimal currentSrAmount = tx.srAmount;
      Decimal profitLossPercentage = Decimal.zero;
      Decimal compoundedGain = Decimal.zero;

      double profitLevel = 0;
      double gainLevel = 0;

      if (tx.isFinalized) {
        profitLoss = Decimal.zero;
        profitLevel = 0;
        rowRate = tx.rate;
        currentValue = tx.balance;
      } else if (hasRate && tx.balance != Decimal.zero && !tx.isClosed) {
        if (tx.isPartial) {
          currentSrAmount = Math.multiply(Math.divide(tx.balance, tx.rrAmount), tx.srAmount);
        }

        currentValue = _isReversed ? Math.multiply(tx.balance, currentRate) : Math.divide(tx.balance, currentRate);
        profitLoss = Math.subtract(currentValue, currentSrAmount);
        profitLossPercentage = Math.multiply(Math.divide(profitLoss, currentSrAmount), Decimal.fromInt(100));

        if (profitLoss > Decimal.zero) {
          profitLevel = 1;
        } else if (profitLoss < Decimal.zero) {
          profitLevel = -1;
        }

        compoundedGain = _compoundCache[tx.tid] ??= _calc.totalCompoundedProfitLoss(tx, txsMap: branchMap);

        if (compoundedGain > Decimal.zero) {
          gainLevel = 1;
        } else if (profitLoss < Decimal.zero) {
          gainLevel = -1;
        }
      }

      final root = tx.isRoot ? tx : txController.getRoot(tx);
      final rootSymbol = _cryptosController.getSymbol(root?.srId ?? 0);

      tableData.add({
        'capitalRaw': capitalUsed == Decimal.zero ? null : capitalUsed,
        'compoundRaw': compoundedGain == Decimal.zero ? null : compoundedGain,
        'rateRaw': !hasRate ? null : rowRate,
        'valueRaw': !hasRate ? null : currentValue,
        'profitLossRaw': !hasRate ? null : profitLoss,
        'profitLossPercentageRaw': !hasRate ? null : profitLossPercentage,
        'profitLevel': profitLevel,
        'gainLevel': gainLevel,
        'tx': tx,

        '_current': currentValue.toDouble(),
        '_profit': profitLoss.toDouble(),
        '_profitPercentage': profitLossPercentage.toDouble(),
        '_capitalUsed': capitalUsed.toDouble(),
        '_capitalSymbol': rootSymbol,
        '_compound': compoundedGain.toDouble(),
      });
    }

    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    tableColumns = [
      WidgetsTableColumn(label: Text('Date '), fixedWidth: 100, onSort: sortableSorters['timestamp']),
      WidgetsTableColumn(
        label: WidgetsHeader(title: (!isCapital) ? 'From ' : 'Capital ', subtitle: _sourceSymbol),
        onSort: sortableSorters["srAmount"],
      ),
    ];

    if (isCapital) {
      tableColumns.add(
        WidgetsTableColumn(
          label: WidgetsHeader(title: 'Balance ', subtitle: _resultSymbol),
          onSort: sortableSorters["balance"],
        ),
      );
    } else {
      tableColumns = [
        ...tableColumns,
        ...[
          WidgetsTableColumn(
            label: WidgetsHeader(title: 'To ', subtitle: _resultSymbol),
            onSort: sortableSorters["rrAmount"],
          ),

          WidgetsTableColumn(
            label: WidgetsHeader(title: 'Balance ', subtitle: _resultSymbol),
            onSort: sortableSorters["balance"],
          ),

          WidgetsTableColumn(
            label: WidgetsHeader(
              title: 'Ex. Rate ',
              subtitle: _isReversed ? '$_sourceSymbol / $_resultSymbol' : '$_resultSymbol / $_sourceSymbol',
            ),
            onSort: sortableSorters["rate"],
          ),

          WidgetsTableColumn(
            label: WidgetsHeader(
              title: 'Cu. Rate ',
              subtitle: _isReversed ? '$_sourceSymbol / $_resultSymbol' : '$_resultSymbol / $_sourceSymbol',
            ),
          ),

          WidgetsTableColumn(
            label: WidgetsHeader(title: 'Cu. Value ', subtitle: _sourceSymbol),
            onSort: sortableSorters["current"],
          ),

          WidgetsTableColumn(
            label: WidgetsHeader(title: 'Profit/Loss ', subtitle: _sourceSymbol),
            onSort: sortableSorters["profit"],
          ),

          WidgetsTableColumn(
            fixedWidth: 80,
            label: WidgetsHeader(title: 'P/L ', subtitle: "%"),
            onSort: sortableSorters["profitPercentage"],
          ),

          if (_isCompound)
            WidgetsTableColumn(
              label: WidgetsHeader(title: 'Gain ', subtitle: _resultSymbol),
              onSort: sortableSorters["compound"],
            ),
        ],
      ];
    }

    tableColumns = [
      ...tableColumns,
      ...[
        WidgetsTableColumn(
          label: WidgetsHeader(title: 'Cap. Used'),
          onSort: sortableSorters["capital"],
        ),
        WidgetsTableColumn(label: Text('Status '), fixedWidth: 70, onSort: sortableSorters["status"]),
      ],
    ];

    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(Map<String, dynamic> row) {
    final tx = row['tx'] as TransactionsModel;
    final canSelect = tx.isActive || tx.isPartial;

    List<Widget> cells = [
      WidgetsWithTooltip(WidgetsTextSelectable(tx.timestampAsFormattedDate), tx.noteText, tx.meta['accent_color']),

      WidgetsTextSelectable(tx.srAmountText),
    ];

    if (isCapital) {
      cells = [...cells, WidgetsTextSelectable(tx.balanceText)];
    } else {
      cells = [
        ...cells,
        WidgetsTextSelectable(tx.rrAmountText),

        WidgetsTextSelectable(tx.balanceText),

        WidgetsTextSelectable(_isReversed ? tx.rateReversedText : tx.rateText),

        WidgetsTextBalance(
          text: row['rate'] ??= row['rateRaw'] == null ? '-' : Utils.formatSmartDecimal(row['rateRaw']),
          value: row['profitLevel'],
          hidePrefix: true,
        ),

        WidgetsTextBalance(
          text: row['value'] ??= row['valueRaw'] == null ? '-' : Utils.formatSmartDecimal(row['valueRaw']),
          value: row['profitLevel'],
          hidePrefix: true,
        ),

        WidgetsTextBalance(
          text: row['profitLoss'] ??= row['profitLossRaw'] == null ? '-' : Utils.formatSmartDecimal(row['profitLossRaw']),
          value: row['profitLevel'],
          hidePrefix: true,
        ),

        WidgetsTextBalance(
          text: row['profitLossPercentage'] ??= row['profitLossPercentageRaw'] == null
              ? '-'
              : Utils.formatSmartDecimal(row['profitLossPercentageRaw'], maxDecimals: 2, limitDecimals: 4),
          value: row['profitLevel'],
          hidePrefix: true,
        ),

        if (_isCompound)
          WidgetsTextBalance(
            text: row['compound'] ??= row['compoundRaw'] == null ? '-' : Utils.formatSmartDecimal(row['compoundRaw']),
            value: row['gainLevel'],
            hidePrefix: true,
          ),
      ];
    }

    cells = [
      ...cells,
      WidgetsTextSelectable(
        row['capital'] ??= row['capitalRaw'] == null ? '-' : "${Utils.formatSmartDecimal(row['capitalRaw'])} ${row['_capitalSymbol']}",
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
    ];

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
      cells: cells,
    );
  }

  Widget tableBuild() {
    return SizedBox(
      width: double.infinity,
      height: tableCalculateHeight(),
      child: WidgetsVirtualizedTable<Map<String, dynamic>>(
        vController: widget.vController,
        positionTop: widget.positionTop,
        data: tableData,
        rowBuilder: tableBuildRow,
        columnCount: tableBuildColumns().length,
        childBuilder: (rows, hController) => WidgetsTable(
          key: Key("table-active-${widget.srid}-${widget.rrid}"),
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
    return LayoutBuilder(
      key: Key("header-${widget.srid}-${widget.rrid}"),
      builder: (context, constraints) {
        if (constraints.maxWidth > 1000) {
          return Row(
            spacing: 20,
            children: [
              WidgetsHeader(
                key: Key("title-${widget.srid}-${widget.rrid}"),
                title: isCapital ? ' $_sourceSymbol Capital' : ' $_sourceSymbol to $_resultSymbol Trades',
                subtitle: isCapital ? ' Coin ID: ${widget.srid}' : ' Coin ID: ${widget.srid} - ${widget.rrid}',
              ),
              Expanded(child: _buildPanels()),
              _buildActions(),
            ],
          );
        } else {
          return Column(
            spacing: 10,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: WidgetsHeader(
                  key: Key("title-${widget.srid}-${widget.rrid}"),
                  title: isCapital ? '$_sourceSymbol Capital' : '$_sourceSymbol to $_resultSymbol Trades',
                  subtitle: isCapital ? 'Coin ID: ${widget.srid}' : 'Coin ID: ${widget.srid} - ${widget.rrid}',
                  centered: true,
                ),
              ),
              _buildActions(),
              _buildPanels(),
            ],
          );
        }
      },
    );
  }

  Widget _buildActions() {
    final btnIconSize = 18.0;
    final btnSize = const Size(40, 40);
    final btnPadding = EdgeInsets.all(0);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (!isCapital)
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                SizedBox(
                  width: 180,
                  height: 40,
                  child: WidgetsFieldsAmount(
                    key: Key(_isReversed ? "Reversed" : "Normal"),
                    title: "Custom Rates",
                    suffixText: _isReversed ? _resultSymbol : _sourceSymbol,
                    helperText: _averageRate.toStringAsFixed(8),
                    initialValue: _customRate != null ? Utils.formatSmartDecimal(_customRate!) : "",
                    allowCopy: false,
                    allowRate: true,
                    onRetrievingRate: _rateAmountRetrieveAction,
                    onChanged: _rateAmountChangeAction,
                  ),
                ),

                WidgetsButtonsAction(
                  icon: Icons.swap_horiz,
                  padding: btnPadding,
                  iconSize: btnIconSize,
                  minimumSize: btnSize,
                  tooltip: _isReversed ? "Click to Inverse rate" : "Click to reverse rate",
                  evaluator: _reverseActionEvaluator,
                  onPressed: _reverseRateAction,
                ),
              ],
            ),

          TransactionsWidgetsButtonsBatch(
            parentContext: widget.parentContext,
            srid: widget.srid,
            rrid: widget.rrid,
            txs: txs,
            rate: nonReversedEffectiveRate ?? Decimal.zero,
            balance: _calc.totalActiveSourceBalance(txs),
            linkableKey: "active-screen",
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
      ),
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
                    key: Key("panels-${widget.srid}-${widget.rrid}"),
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    spacing: 16,
                    children: [
                      if (isCapital)
                        TransactionsWidgetsPanelItem(
                          title: 'Total Capital',
                          subtitle: '${Utils.formatSmartDecimal(_totalCapital)} $_sourceSymbol',
                        ),

                      if (_totalBalance != Decimal.zero || _totalSourceBalance != Decimal.zero)
                        TransactionsWidgetsPanelItem(
                          title: 'Total Balance',
                          subtitle: isCapital
                              ? '${Utils.formatSmartDecimal(_totalBalance)} $_sourceSymbol'
                              : '${Utils.formatSmartDecimal(_totalSourceBalance)} $_sourceSymbol - ${Utils.formatSmartDecimal(_totalBalance)} $_resultSymbol',
                        ),

                      if (isCapital)
                        TransactionsWidgetsPanelItem(
                          title: 'Total Used',
                          subtitle: '${Utils.formatSmartDecimal(_totalCapitalUsed)} $_sourceSymbol',
                        ),

                      if (!isCapital && _averageRate != Decimal.zero)
                        TransactionsWidgetsPanelItem(title: 'Avg Rate', subtitle: Utils.formatSmartDecimal(_averageRate)),

                      if (_totalProfit != Decimal.zero)
                        TransactionsWidgetsPanelItem(
                          title: 'Profit',
                          subtitle: "${Utils.formatSmartDecimal(_totalProfit)} $_sourceSymbol",
                          value: _totalProfit.toDouble(),
                        ),

                      if (_totalLoss != Decimal.zero)
                        TransactionsWidgetsPanelItem(
                          title: 'Loss',
                          subtitle: Utils.formatSmartDecimal(_totalLoss),
                          value: _totalLoss.toDouble(),
                        ),

                      if (_totalPL != Decimal.zero)
                        TransactionsWidgetsPanelItem(
                          title: 'Total P/L',
                          subtitle: "${Utils.formatSmartDecimal(_totalPL)} $_sourceSymbol",
                          value: _plPercentage.toDouble(),
                        ),

                      if (_plPercentage != Decimal.zero)
                        TransactionsWidgetsPanelItem(
                          title: 'P/L %',
                          subtitle: '${Utils.formatSmartDecimal(_plPercentage, maxDecimals: 2)}%',
                          value: _plPercentage.toDouble(),
                        ),

                      if (_totalGain != Decimal.zero)
                        TransactionsWidgetsPanelItem(
                          title: 'Total Gain',
                          subtitle: "${Utils.formatSmartDecimal(_totalGain)} $_resultSymbol",
                          value: _totalGain.toDouble(),
                        ),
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

  void _calculateProfitLoss() {
    if (txs.isEmpty) {
      return;
    }

    final hasSelection = selectableHasSelectedRows();
    final selectedTxIds = hasSelection ? selectableGetSelectedRows() : null;

    final ftxs = txs.where((tx) {
      return (hasSelection && !selectedTxIds!.contains(tx.uuid)) ? false : true;
    }).toList();

    final stxs = ftxs.where((tx) {
      return (tx.isActive || tx.isPartial || tx.isFinalized);
    }).toList();

    final atxs = stxs.where((tx) {
      return !tx.isFinalized;
    }).toList();

    final txsMap = txController.getIndexedMap();

    _totalGain = Decimal.zero;
    _isCompound = false;

    for (final tx in atxs) {
      final gain = _compoundCache[tx.tid] ??= _calc.totalCompoundedProfitLoss(tx, txsMap: txsMap);
      if (gain != Decimal.zero) {
        _totalGain = Math.add(_totalGain, gain);
        _isCompound = true;
      }
    }
    _averageRate = _calc.averageExchangedRate(ftxs, reverse: _isReversed);
    _currentRate = _customRate ?? effectiveMarketRate ?? Decimal.zero;
    _totalSourceBalance = _calc.totalSourceBalance(ftxs, shrinkPartial: true);
    _totalBalance = _calc.totalBalance(stxs);
    _totalPL = _calc.totalProfitLoss(atxs, _currentRate, reverse: _isReversed, shrinkPartial: true);
    _totalProfit = _calc.totalProfit(atxs, _currentRate, reverse: _isReversed, shrinkPartial: true);
    _totalLoss = _calc.totalLoss(atxs, _currentRate, reverse: _isReversed, shrinkPartial: true);
    _plPercentage = _calc.profitLossPercentage(atxs, _currentRate, reverse: _isReversed, shrinkPartial: true);
    _totalCapital = _calc.totalCapitalAmount(ftxs);
    _totalCapitalUsed = Math.subtract(_totalCapital, _totalBalance);

    if (isCapital) {
      _totalProfit = (_totalCapital < _totalBalance) ? (_totalBalance - _totalCapital) : Decimal.zero;
      _totalPL = _totalProfit;
      _plPercentage = _totalProfit > Decimal.zero ? Math.divide(_totalCapital, _totalProfit) : Decimal.zero;
    }
  }

  void _reverseRateAction(WidgetsButtonsActionState s) {
    _isReversed = !_isReversed;
    if (_customRate != null) {
      _setCustomRate(Math.divide(Decimal.one, _customRate!));
    }

    // BugFix: Dont link to rateable to prevent double inversing!
    _currentRate = _customRate ?? effectiveMarketRate ?? Decimal.zero;
    _calculateProfitLoss();
    tablePopulateData();
    sortableApplySorting();

    states.set("[np]-$cardKey-is-reversed", _isReversed);
  }

  void _reverseActionEvaluator(WidgetsButtonsActionState s) {
    if (_isReversed) {
      s.action();
    } else {
      s.normal();
    }
  }

  void _rateAmountChangeAction(String value) {
    // Nullify the promise contract!
    rateableStateUpdater = null;

    if (_debounce?.isActive ?? false) _debounce!.cancel();

    final newValue = Decimal.tryParse(value);
    if (_customRate != newValue) {
      _debounce = Timer(Duration(milliseconds: 100), () {
        _setCustomRate(newValue);
        rateableGetRate(refresh: false, silent: true);
      });
    }
  }

  void _rateAmountRetrieveAction(void Function(String value, String helperText) updateState) {
    // Store the callback to act as promise contract!
    rateableStateUpdater = updateState;
    rateableStateUpdater?.call("", "Retrieving rate...");
    rateableGetRate(refresh: false, reversed: _isReversed);
  }

  void _toggleShowAction(WidgetsButtonsActionState b) {
    setState(() {
      _isOpen = !_isOpen;
      states.set("tx-group-active-open-$rateableSource-$rateableTarget", _isOpen);
      if (_isOpen && tableData.isEmpty) {
        tablePopulateData();
        sortableApplySorting();
      }
    });

    widget.onToggleChanged.call();
  }

  void _setCustomRate(Decimal? rate) {
    _customRate = rate;
    if (_customRate == null) {
      states.remove("[np]-$cardKey-custom-rate");
    } else {
      states.set("[np]-$cardKey-custom-rate", _customRate);
    }
  }
}
