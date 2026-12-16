import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/decimal.dart';
import '../../../../core/locator.dart';

import '../../../../mixins/actionable.dart';
import '../../../../mixins/rateable.dart';
import '../../../../mixins/selectable_table.dart';
import '../../../../mixins/sortable_table.dart';
import '../../../../mixins/state.dart';
import '../../../../mixins/table.dart';

import '../../../../widgets/buttons/action.dart';
import '../../../../widgets/fields/amount.dart';
import '../../../../widgets/layouts/flexible_row.dart';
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

  late String _sourceSymbol;
  late String _resultSymbol;

  CoreDecimal _currentRate = CoreDecimal.zero;
  CoreDecimal _averageRate = CoreDecimal.zero;
  CoreDecimal _totalActiveBalance = CoreDecimal.zero;
  CoreDecimal _totalSourceBalance = CoreDecimal.zero;
  CoreDecimal _totalBalance = CoreDecimal.zero;
  CoreDecimal _totalPL = CoreDecimal.zero;
  CoreDecimal _totalProfit = CoreDecimal.zero;
  CoreDecimal _totalLoss = CoreDecimal.zero;
  CoreDecimal _totalGain = CoreDecimal.zero;
  CoreDecimal _plPercentage = CoreDecimal.zero;
  CoreDecimal _totalCapital = CoreDecimal.zero;
  CoreDecimal _totalCapitalUsed = CoreDecimal.zero;
  CoreDecimal? _customRate;

  bool _isReversed = false;
  bool _isOpen = true;
  bool _isCompound = false;
  bool _hasCapital = false;

  int _txsVersion = 0;

  Timer? _debounce;

  CoreDecimal? get effectiveMarketRate {
    final m = rateableValue;
    if (m == null) return null;

    return _isReversed ? (m == CoreDecimal.zero ? null : (CoreDecimal.one / m)) : m;
  }

  CoreDecimal? get nonReversedEffectiveRate {
    final c = _customRate;
    if (c != null) {
      return _isReversed
          ? c == CoreDecimal.zero
                ? CoreDecimal.zero
                : (CoreDecimal.one / c)
          : c;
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

    crxController = CoreLocator.getit<CryptosController>();
    _sourceSymbol = crxController.getSymbol(widget.srid) ?? 'Unknown Coin';
    _resultSymbol = crxController.getSymbol(widget.rrid) ?? 'Unknown Coin';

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

  @override
  void sortableApplySorting({bool pauseRefresh = false}) {
    sortableRate = _customRate ?? effectiveMarketRate ?? CoreDecimal.zero;
    sortableRateIsReversed = _isReversed;

    super.sortableApplySorting(pauseRefresh: pauseRefresh);
  }

  List<Map<String, dynamic>> tablePopulateData() {
    tableData = <Map<String, dynamic>>[];
    sortableRate = _customRate ?? effectiveMarketRate ?? CoreDecimal.zero;
    sortableRateIsReversed = _isReversed;

    if (_isOpen == false) {
      return tableData;
    }

    for (final tx in txs) {
      if (!_hasCapital) {
        _hasCapital = txController.getCapitalUsed(tx) > CoreDecimal.zero;
      }

      tableData.add({'tx': tx});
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
        if (_hasCapital)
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

    sortableRate = _customRate ?? effectiveMarketRate ?? CoreDecimal.zero;
    sortableRateIsReversed = _isReversed;

    row['_compound'] = sortableGetCompound(row);
    row['_capitalSymbol'] = sortableGetCapitalSymbol(row);
    row['_capitalUsed'] = sortableGetCapitalUsed(row);
    row['_current'] = sortableGetCurrentValue(row);
    row['_profit'] = sortableGetProfit(row);
    row['_profitPercentage'] = sortableGetProfitPercentage(row);

    double pl = 0.0;
    if (row['_profit'] > CoreDecimal.zero) {
      pl = 1.0;
    } else if (row['_profit'] < CoreDecimal.zero) {
      pl = -1.0;
    }

    double gl = 0.0;
    if (row['_compound'] > CoreDecimal.zero) {
      gl = 1.0;
    } else if (row['_compound'] < CoreDecimal.zero) {
      gl = -1.0;
    }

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
          text: row['rate'] ??= (sortableRate == CoreDecimal.zero) ? '-' : sortableRate.toStringFormatted(),
          value: pl,
          hidePrefix: true,
        ),

        WidgetsTextBalance(
          text: row['value'] ??= (sortableRate == CoreDecimal.zero || row['_current'] == CoreDecimal.zero)
              ? '-'
              : row['_current'].toStringFormatted(),
          value: pl,
          hidePrefix: true,
        ),

        WidgetsTextBalance(
          text: row['profitLoss'] ??= (sortableRate == CoreDecimal.zero || row['_profit'] == CoreDecimal.zero)
              ? '-'
              : row['_profit'].toStringFormatted(),
          value: pl,
          hidePrefix: true,
        ),

        WidgetsTextBalance(
          text: row['profitLossPercentage'] ??= (sortableRate == CoreDecimal.zero || row['_profitPercentage'] == CoreDecimal.zero)
              ? '-'
              : row['_profitPercentage'].toStringFormatted(maxDecimals: 2, limitDecimals: 4),
          value: pl,
          hidePrefix: true,
        ),

        if (_isCompound)
          WidgetsTextBalance(
            text: row['compound'] ??= (row['_compound'] == CoreDecimal.zero) ? '-' : row['_compound'].toStringFormatted(),
            value: gl,
            hidePrefix: true,
          ),
      ];
    }

    cells = [
      ...cells,
      if (_hasCapital)
        WidgetsTextSelectable(
          row['capital'] ??= (row['_capitalUsed'] == CoreDecimal.zero)
              ? '-'
              : "${row['_capitalUsed'].toStringFormatted()} ${row['_capitalSymbol']}",
        ),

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
              selectableSetSelected(tx.uuid, v!, refresh: false);
              _calculateProfitLoss();
              setState(() {});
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
    final btnIconSize = 18.0;
    final btnSize = const Size(40, 40);
    final btnPadding = EdgeInsets.all(0);

    return WidgetsLayoutFlexibleRow(
      key: Key("header-${widget.srid}-${widget.rrid}"),
      breakpoint: 1000,
      stackOnNarrowLeft: true,
      centerOnNarrowLeft: true,
      stackOnNarrowRight: true,
      centerOnNarrowRight: true,
      left: (isNarrow, constraints) => [
        WidgetsHeader(
          key: Key("title-${widget.srid}-${widget.rrid}"),
          title: isCapital ? ' $_sourceSymbol Capital' : ' $_sourceSymbol to $_resultSymbol Trades',
          subtitle: isCapital ? ' Coin ID: ${widget.srid}' : ' Coin ID: ${widget.srid} - ${widget.rrid}',
          centered: isNarrow,
        ),
      ],
      middle: (isNarrow, constraints) => [
        if (isCapital)
          TransactionsWidgetsPanelItem(title: 'Total Capital', subtitle: '${_totalCapital.toStringFormatted()} $_sourceSymbol'),

        if (_totalBalance != CoreDecimal.zero || _totalSourceBalance != CoreDecimal.zero)
          TransactionsWidgetsPanelItem(
            title: 'Total Balance',
            subtitle: isCapital
                ? '${_totalBalance.toStringFormatted()} $_sourceSymbol'
                : '${_totalSourceBalance.toStringFormatted()} $_sourceSymbol - ${_totalBalance.toStringFormatted()} $_resultSymbol',
          ),

        if (isCapital)
          TransactionsWidgetsPanelItem(title: 'Total Used', subtitle: '${_totalCapitalUsed.toStringFormatted()} $_sourceSymbol'),

        if (!isCapital && _averageRate != CoreDecimal.zero)
          TransactionsWidgetsPanelItem(title: 'Avg Rate', subtitle: _averageRate.toStringFormatted()),

        if (_totalProfit != CoreDecimal.zero)
          TransactionsWidgetsPanelItem(
            title: 'Profit',
            subtitle: "${_totalProfit.toStringFormatted()} $_sourceSymbol",
            value: _totalProfit.toDouble(),
          ),

        if (_totalLoss != CoreDecimal.zero)
          TransactionsWidgetsPanelItem(title: 'Loss', subtitle: _totalLoss.toStringFormatted(), value: _totalLoss.toDouble()),

        if (_totalPL != CoreDecimal.zero)
          TransactionsWidgetsPanelItem(
            title: 'Total P/L',
            subtitle: "${_totalPL.toStringFormatted()} $_sourceSymbol",
            value: _plPercentage.toDouble(),
          ),

        if (_plPercentage != CoreDecimal.zero)
          TransactionsWidgetsPanelItem(
            title: 'P/L %',
            subtitle: '${_plPercentage.toStringFormatted(maxDecimals: 2)}%',
            value: _plPercentage.toDouble(),
          ),

        if (_totalGain != CoreDecimal.zero)
          TransactionsWidgetsPanelItem(
            title: 'Total Gain',
            subtitle: "${_totalGain.toStringFormatted()} $_resultSymbol",
            value: _totalGain.toDouble(),
          ),
      ],
      right: (isNarrow, constraints) => [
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
                  initialValue: _customRate != null ? _customRate!.toStringFormatted() : "",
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
          rate: nonReversedEffectiveRate ?? CoreDecimal.zero,
          balance: _totalActiveBalance,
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

    _totalGain = CoreDecimal.zero;
    _isCompound = false;

    for (final tx in atxs) {
      final gain = txController.getCompoundedGain(tx);
      if (gain != CoreDecimal.zero) {
        _totalGain = (_totalGain + gain);
        _isCompound = true;
      }
    }
    _averageRate = _calc.averageExchangedRate(ftxs, reverse: _isReversed);
    _currentRate = _customRate ?? effectiveMarketRate ?? CoreDecimal.zero;
    _totalActiveBalance = _calc.totalActiveSourceBalance(txs);
    _totalSourceBalance = _calc.totalSourceBalance(ftxs, shrinkPartial: true);
    _totalBalance = _calc.totalBalance(stxs);
    _totalPL = _calc.totalProfitLoss(atxs, _currentRate, reverse: _isReversed, shrinkPartial: true);
    _totalProfit = _calc.totalProfit(atxs, _currentRate, reverse: _isReversed, shrinkPartial: true);
    _totalLoss = _calc.totalLoss(atxs, _currentRate, reverse: _isReversed, shrinkPartial: true);
    _plPercentage = _calc.profitLossPercentage(atxs, _currentRate, reverse: _isReversed, shrinkPartial: true);
    _totalCapital = _calc.totalCapitalAmount(ftxs);
    _totalCapitalUsed = (_totalCapital - _totalBalance);

    if (isCapital) {
      _totalProfit = _totalCapital < _totalBalance ? (_totalBalance - _totalCapital) : CoreDecimal.zero;
      _totalPL = _totalProfit;
      _plPercentage = _totalProfit.sign > 0 ? (_totalCapital / _totalProfit) : CoreDecimal.zero;
    }
  }

  void _reverseRateAction(WidgetsButtonsActionState s) {
    _isReversed = !_isReversed;
    if (_customRate != null) {
      _setCustomRate((CoreDecimal.one / _customRate!));
    }

    // BugFix: Dont link to rateable to prevent double inversing!
    _currentRate = _customRate ?? effectiveMarketRate ?? CoreDecimal.zero;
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

    final newValue = CoreDecimal.tryParse(value);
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

  void _setCustomRate(CoreDecimal? rate) {
    _customRate = rate;
    if (_customRate == null) {
      states.remove("[np]-$cardKey-custom-rate");
    } else {
      states.set("[np]-$cardKey-custom-rate", _customRate);
    }
  }
}
