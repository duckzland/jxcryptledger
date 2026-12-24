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
import '../../mixins/sortable_table.dart';

import '../../model.dart';

import '../buttons/batch.dart';
import '../buttons/action.dart';

import '../panel_item.dart';
import '../status_text.dart';

class TransactionsWidgetsCardsOverview extends StatefulWidget {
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

  const TransactionsWidgetsCardsOverview({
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
  State<TransactionsWidgetsCardsOverview> createState() => _TransactionsWidgetsCardsOverviewState();
}

class _TransactionsWidgetsCardsOverviewState extends State<TransactionsWidgetsCardsOverview>
    with
        MixinsActionable,
        MixinsState,
        MixinsTable<TransactionsWidgetsCardsOverview, TransactionsModel>,
        MixinsSelectableTable<TransactionsWidgetsCardsOverview, TransactionsModel>,
        MixinsSortableTable<TransactionsWidgetsCardsOverview, TransactionsModel>,
        MixinsRateable<TransactionsWidgetsCardsOverview>,
        TransactionsMixinsSortableTable<TransactionsWidgetsCardsOverview, TransactionsModel>,
        TransactionsMixinsActions {
  final TransactionCalculation _calc = const TransactionCalculation();

  late String _resultSymbol;

  CoreDecimal _totalGain = CoreDecimal.zero;
  CoreDecimal _currentHolding = CoreDecimal.zero;
  CoreDecimal _currentUsd = CoreDecimal.zero;
  CoreDecimal _finalizedBalance = CoreDecimal.zero;
  CoreDecimal _acquiredAmount = CoreDecimal.zero;

  bool _isOpen = true;

  bool? _isCompound;
  bool? _hasCapital;

  int _txsVersion = 0;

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

    txController = CoreLocator.get<TransactionsController>();
    crxController = CoreLocator.get<CryptosController>();

    _txsVersion = txController.version;
    _isOpen = widget.isOpen;

    txs = List.of(widget.transactions);

    _resultSymbol = crxController.getSymbol(widget.id) ?? 'Unknown Coin';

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
        sortableApplySorting(pauseRefresh: true);
      }
      return;
    }

    if (_txsVersion == txController.version && identical(oldWidget.transactions, widget.transactions)) {
      return;
    }

    txs = List.of(widget.transactions);

    _txsVersion = txController.version;
    _isCompound = null;
    _hasCapital = null;

    checkForClosable();
    checkForDeletable();
    checkForFinalizable();
    checkForRefundable();
    checkForUpdatable();

    rateableGetRate(refresh: false, silent: true);

    _calculateProfitLoss();
    tablePopulateData();
    sortableApplySorting(pauseRefresh: true);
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

  List<TransactionsModel> tablePopulateData() {
    tableData = <TransactionsModel>[];

    if (_isOpen == false) {
      return tableData;
    }

    if (_hasCapital == null || _isCompound == null) {
      for (final tx in txs) {
        if (_hasCapital == null && txController.getTotalCapitalUsed(tx) > CoreDecimal.zero) {
          _hasCapital = true;
        }

        if (_isCompound == null && txController.getTotalCompoundedGain(tx) > CoreDecimal.zero) {
          _isCompound = true;
        }

        if (_hasCapital == true && _isCompound == true) break;
      }

      _hasCapital ??= false;
      _isCompound ??= false;
    }

    tableData = txs;

    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    tableColumns = [
      WidgetsTableColumn(label: const Text('Date '), fixedWidth: 100, onSort: sortableSorters["timestamp"]),
      WidgetsTableColumn(label: const Text('From '), onSort: sortableSorters["srAmount"]),
      WidgetsTableColumn(
        label: WidgetsHeader(title: 'To ', subtitle: _resultSymbol),

        onSort: sortableSorters["rrAmount"],
      ),
      WidgetsTableColumn(
        label: WidgetsHeader(title: 'Balance ', subtitle: _resultSymbol),

        onSort: sortableSorters["balance"],
      ),
      WidgetsTableColumn(
        label: const WidgetsHeader(title: 'Balance ', subtitle: 'USDT'),

        onSort: sortableSorters["balance"],
      ),
      WidgetsTableColumn(label: const Text('Exchanged Rate '), onSort: sortableSorters["rate"]),

      if (_hasCapital == true) WidgetsTableColumn(label: const Text('Capital Used '), onSort: sortableSorters["capital"]),

      if (_isCompound == true)
        WidgetsTableColumn(
          label: WidgetsHeader(title: 'Gain ', subtitle: _resultSymbol),
          onSort: sortableSorters["compound"],
        ),

      WidgetsTableColumn(label: const Text('Status '), fixedWidth: 70, onSort: sortableSorters["status"]),
    ];

    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(TransactionsModel tx) {
    final canSelect = tx.isActive || tx.isPartial;

    final usdValue = (tx.balance * (rateableValue ?? CoreDecimal.zero));

    final sourceSymbol = crxController.getSymbol(tx.srId);
    final compound = sortableGetCompound(tx);
    final capitalSymbol = sortableGetCapitalSymbol(tx);
    final capitalUsed = sortableGetCapitalUsed(tx);

    double gl = 0.0;
    if (compound > CoreDecimal.zero) {
      gl = 1.0;
    } else if (compound < CoreDecimal.zero) {
      gl = -1.0;
    }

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
      cells: [
        WidgetsWithTooltip(WidgetsTextSelectable(tx.timestampAsFormattedDate), tx.noteText, tx.meta['accent_color']),

        WidgetsTextSelectable(tx.isCapital ? 'Capital' : '${tx.srAmountText} $sourceSymbol'),

        WidgetsTextSelectable(tx.rrAmountText),

        WidgetsTextSelectable(tx.balanceText),

        WidgetsTextSelectable(usdValue == CoreDecimal.zero || !tx.isTradable ? '-' : usdValue.toStringFormatted(limitDecimals: 2)),

        tx.isCapital ? const Text('-') : WidgetsTextSelectable('${tx.rateText} $_resultSymbol/$sourceSymbol'),

        if (_hasCapital == true)
          capitalUsed == CoreDecimal.zero ? const Text('-') : WidgetsTextSelectable("${capitalUsed.toStringFormatted()} $capitalSymbol"),

        if (_isCompound == true)
          compound == CoreDecimal.zero
              ? const Text('-')
              : WidgetsTextBalance(text: compound.toStringFormatted(), value: gl, hidePrefix: true),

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
          key: Key("table-overview-${widget.id}"),
          isAllSelected: selectableHasSelectedRows,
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
        TransactionsWidgetsPanelItem(title: "Total Acquired", subtitle: "${_acquiredAmount.toStringFormatted()} $_resultSymbol"),

        TransactionsWidgetsPanelItem(title: "Total Balance", subtitle: "${_currentHolding.toStringFormatted()} $_resultSymbol"),

        if (_currentUsd > CoreDecimal.zero && _resultSymbol != "USDT")
          TransactionsWidgetsPanelItem(title: "Current Value", subtitle: "${_currentUsd.toStringFormatted(limitDecimals: 2)} USDT"),

        if (_finalizedBalance > CoreDecimal.zero)
          TransactionsWidgetsPanelItem(title: "Total Finalized", subtitle: "${_finalizedBalance.toStringFormatted()} $_resultSymbol"),

        if (_totalGain != CoreDecimal.zero)
          TransactionsWidgetsPanelItem(
            title: 'Total Gain',
            subtitle: "${_totalGain.toStringFormatted()} $_resultSymbol",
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

    for (final tx in stxs) {
      if (tx.isFinalized) continue;
      final gain = txController.getTotalCompoundedGain(tx);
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
