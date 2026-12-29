import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/exceptions.dart';
import '../../../app/theme.dart';
import '../../../core/abstracts/exceptions.dart';
import '../../../core/decimal.dart';
import '../../../core/locator.dart';
import '../../../core/log.dart';
import '../../../core/utils.dart';
import '../../../mixins/rateable.dart';
import '../../../mixins/selectable_table.dart';
import '../../../mixins/state.dart';
import '../../../mixins/table.dart';
import '../../../widgets/async_loader.dart';
import '../../../widgets/buttons/action.dart';
import '../../../widgets/dialogs/alert.dart';
import '../../../widgets/fields/accent_colors.dart';
import '../../../widgets/fields/amount.dart';
import '../../../widgets/fields/crypto_search.dart';
import '../../../widgets/fields/textarea.dart';
import '../../../widgets/header.dart';
import '../../../widgets/notify.dart';
import '../../../widgets/panel.dart';
import '../../../widgets/table/column.dart';
import '../../../widgets/table/row.dart';
import '../../../widgets/table/table.dart';
import '../../../widgets/virtualized/table.dart';
import '../../../widgets/text/selectable.dart';
import '../../../widgets/with_tooltip.dart';
import '../../cryptos/controller.dart';
import '../batch/ops.dart';
import '../calculations.dart';
import '../controller.dart';
import '../helper.dart';
import '../model.dart';

class TransactionsDialogsBatchTrade extends StatefulWidget {
  final int srId;
  final List<TransactionsModel>? transactions;
  final void Function(Object? error)? onSave;

  const TransactionsDialogsBatchTrade({super.key, required this.srId, required this.onSave, this.transactions});

  @override
  State<TransactionsDialogsBatchTrade> createState() => _TransactionsDialogsBatchTradeState();
}

class _TransactionsDialogsBatchTradeState extends State<TransactionsDialogsBatchTrade>
    with
        MixinsState,
        MixinsTable<TransactionsDialogsBatchTrade, TransactionsModel>,
        MixinsSelectableTable<TransactionsDialogsBatchTrade, TransactionsModel>,
        MixinsRateable<TransactionsDialogsBatchTrade> {
  CryptosController get cryptoController => CoreLocator.get<CryptosController>();
  TransactionsController get txController => CoreLocator.get<TransactionsController>();

  final _calc = const TransactionCalculation();

  final _formKey = GlobalKey<FormState>();

  late String _selectedSymbol;
  late CoreDecimal _maxAmount;
  late List<TransactionsModel> txs;

  late TextEditingController rateController;
  late TextEditingController toController;
  late TextEditingController fromController;

  CoreDecimal _fromAmount = CoreDecimal.zero;
  CoreDecimal _toAmount = CoreDecimal.zero;

  Color? _accentColor;
  String _targetSymbol = "";
  String? _noteEntry;

  bool _isTakeProfit = false;
  bool _isCustomAmount = false;
  bool _isReversed = false;
  bool _showNotes = false;
  bool _showAmount = false;

  bool _isProcessing = false;
  bool _isExiting = false;

  ({Map<String, CoreDecimal> from, Map<String, CoreDecimal> to}) _allocations = (from: {}, to: {});

  int _txsVersion = 0;

  Timer? _debounce;

  final Map<String, CoreDecimal> _compoundedProfits = {};

  final ScrollController tableScrollController = ScrollController();

  @override
  double get tableHeightOffset => _showNotes ? 400 : 360;

  @override
  double get tableHeadingHeightOffset => 0;

  @override
  void initState() {
    super.initState();
    rateableSource = widget.srId;

    _txsVersion = txController.version;

    final source = widget.transactions;
    final filtered = <TransactionsModel>[];
    final selectedUuids = <String>[];

    if (source != null) {
      for (var i = 0; i < source.length; i++) {
        final tx = source[i];
        if (tx.isActive || tx.isPartial) {
          filtered.add(tx);
          selectedUuids.add(tx.uuid);
        }
      }
    }

    txs = filtered;

    rateController = TextEditingController();
    toController = TextEditingController();
    fromController = TextEditingController();

    _selectedSymbol = cryptoController.getSymbol(widget.srId) ?? 'Unknown Coin';
    _maxAmount = _calc.totalActiveBalance(txs).toDecimalAdaptiveRounding();

    selectableSetRowsSelected(selectedUuids, true, refresh: false);

    _updateCompoundedProfits();
    _updateTableState();
    _updateField();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    rateController.dispose();
    toController.dispose();
    fromController.dispose();
    tableScrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TransactionsDialogsBatchTrade oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (_txsVersion == txController.version) {
      return;
    }

    _txsVersion = txController.version;

    final source = widget.transactions;
    final filtered = <TransactionsModel>[];

    if (source != null) {
      for (var i = 0; i < source.length; i++) {
        final tx = source[i];
        if (tx.isActive || tx.isPartial) {
          filtered.add(tx);
        }
      }
    }

    txs = filtered;

    _updateCompoundedProfits();
    _updateTableState();
    _updateField();
  }

  @override
  void rateableGetCallback(bool hasNewRate) {
    _updateResult(rateableAmount);
    _updateTableState();
  }

  @override
  double tableCalculateAdjustedMaxHeight() {
    double maxHeight = states.get('viewport-height', defaultValue: -1.00);
    final footerHeight = tableHeadingHeight + 12.0;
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

  List<TransactionsModel> tablePopulateData() {
    final selectedTxs = _getSelectedTransactions();
    _allocations = _resolveAllocations(selectedTxs);

    if (!_isTakeProfit) {
      tableData = List<TransactionsModel>.of(txs);
      return tableData;
    }

    final filtered = <TransactionsModel>[];
    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (_compoundedProfits[tx.uuid] != null) {
        filtered.add(tx);
      }
    }

    tableData = filtered;
    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    tableColumns = [
      WidgetsTableColumn(label: const Text('Date '), fixedWidth: 100),
      WidgetsTableColumn(label: const Text('Transactions ')),
      WidgetsTableColumn(label: _showAmount ? const Text('From ') : const Text('Balance ')),
      if (_showAmount)
        WidgetsTableColumn(
          label: WidgetsHeader(
            title: "Rate ",
            subtitle: _isReversed ? "$_targetSymbol - $_selectedSymbol" : "$_selectedSymbol - $_targetSymbol",
          ),
        ),
      if (_showAmount) WidgetsTableColumn(label: const Text('To ')),
    ];

    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(TransactionsModel tx) {
    final canSelect = tx.isActive || tx.isPartial;
    final isSelected = canSelect && selectableIsSelected(tx.uuid);

    final sourceSymbol = cryptoController.getSymbol(tx.srId) ?? 'Unknown Coin';
    final resultSymbol = cryptoController.getSymbol(tx.rrId) ?? 'Unknown Coin';

    String balanceText = '';
    if (isSelected) {
      final fromAmount = _allocations.from[tx.uuid] ?? CoreDecimal.zero;
      final rawBalance = _showAmount
          ? (fromAmount > CoreDecimal.zero ? fromAmount.toStringFormatted(smartDecimal: false, maxDecimals: 18) : '')
          : (tx.balance > CoreDecimal.zero ? tx.balanceTextRaw : '');

      if (rawBalance.isNotEmpty) {
        balanceText = '$rawBalance $resultSymbol';
      }
    }

    String toText = '';
    final toAmount = _allocations.to[tx.uuid];

    if (isSelected && _showAmount && _targetSymbol.isNotEmpty && toAmount != null) {
      toText = '${toAmount.toStringFormatted(smartDecimal: false)} $_targetSymbol';
    }

    return WidgetsTableRow(
      key: ValueKey(tx.uuid),
      selected: isSelected,
      onSelectChanged: canSelect
          ? (v) {
              selectableSetSelected(tx.uuid, v!, refresh: false);
              _updateField();
              _updateResult(rateableAmount);
              _updateTableState();
              setState(() {});
            }
          : null,
      cells: [
        WidgetsWithTooltip(WidgetsTextSelectable(tx.timestampAsFormattedDate), tx.noteText, tx.meta['accent_color']),
        WidgetsTextSelectable('${tx.srAmountTextRaw} $sourceSymbol → ${tx.rrAmountTextRaw} $resultSymbol'),
        WidgetsTextSelectable(balanceText),
        if (_showAmount) WidgetsTextSelectable(isSelected ? (rateableAmount ?? '') : ''),
        if (_showAmount) WidgetsTextSelectable(toText),
      ],
    );
  }

  Widget tableBuild() {
    return SizedBox(
      width: double.infinity,
      height: tableCalculateAdjustedMaxHeight(),
      child: WidgetsVirtualizedTable<TransactionsModel>(
        vController: tableScrollController,
        data: tableData,
        rowBuilder: tableBuildRow,
        columnCount: tableColumns.length,
        lateRefresh: true,
        childBuilder: (rows, hController) {
          final String targetSymbol = cryptoController.getSymbol(rateableTarget ?? 0) ?? "";

          return WidgetsTable(
            vController: tableScrollController,
            hController: hController,
            showFooter: true,
            showCheckbox: true,
            minWidth: 800,
            empty: const Center(
              child: Text("No transactions available", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
            ),
            isAllSelected: selectableHasSelectedRows,
            onSelectAll: (bool? selected) {
              selectableOnSelectAll(() => tableData.map((tx) => tx.uuid))(selected);
              _updateField();
              _updateTableState();
            },
            columns: tableColumns,
            rows: rows,
            footers: [
              WidgetsTableRow(
                key: ValueKey("batch-trade-footer-$_showAmount"),
                cells: [
                  const Text('Total'),
                  const SizedBox.shrink(),
                  WidgetsTextSelectable('${_fromAmount.toStringFormatted(smartDecimal: false)} $_selectedSymbol'),
                  if (_showAmount) const SizedBox.shrink(),
                  if (_showAmount) WidgetsTextSelectable('${_toAmount.toStringFormatted(smartDecimal: false)} $targetSymbol'),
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
    if (_isExiting) {
      return const SizedBox.shrink();
    }

    return RepaintBoundary(
      child: Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxWidth: 1600),
        child: WidgetsPanel(
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 16,
                    children: [
                      if (txs.isNotEmpty) _buildSwitch(),
                      if (txs.isNotEmpty) _buildForm(),
                      if (txs.isNotEmpty) tableBuild(),
                      if (txs.isEmpty)
                        const Center(
                          child: Text("No transactions to trade", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
                        ),
                      _buildActionButton(),
                    ],
                  ),
                ),
              ),
              if (_isProcessing) Positioned.fill(child: WidgetsAsyncLoader.mask()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth > 800) {
            return Column(
              spacing: 10,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 110,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 4, child: WidgetsHeader(spacing: 10, children: [_buildFromTitleField(), _buildFromAmountField()])),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 42),
                        child: const Icon(Icons.arrow_forward, size: 20),
                      ),
                      Expanded(
                        flex: 3,
                        child: WidgetsHeader(subtitle: "To:", subtitleFontSize: 13, spacing: 10, child: _buildRatesAmountField()),
                      ),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 42)),
                      Expanded(
                        flex: 2,
                        child: WidgetsHeader(subtitle: " ", subtitleFontSize: 13, spacing: 10, child: _buildCoinSelectField()),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 42),
                        child: const Icon(Icons.arrow_forward, size: 20),
                      ),
                      Expanded(flex: 3, child: _buildResultAmountField()),
                    ],
                  ),
                ),
                if (_showNotes)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 16,
                    children: [
                      Flexible(flex: 2, child: _buildNotesPanel()),
                      Flexible(flex: 2, child: _buildAccentColorsPanel()),
                    ],
                  ),
              ],
            );
          } else {
            return Wrap(
              direction: Axis.horizontal,
              runSpacing: 20,
              spacing: 10,
              runAlignment: WrapAlignment.center,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(child: WidgetsHeader(spacing: 10, children: [_buildFromTitleField(), _buildFromAmountField()])),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: WidgetsHeader(subtitle: "To:", subtitleFontSize: 13, spacing: 10, child: _buildRatesAmountField()),
                    ),
                  ],
                ),
                Row(children: [Expanded(child: _buildCoinSelectField())]),
                Row(children: [Expanded(child: _buildResultAmountField())]),
                if (_showNotes) Row(children: [Expanded(child: _buildAccentColorsPanel())]),
                if (_showNotes) Row(children: [Expanded(child: _buildNotesPanel())]),
              ],
            );
          }
        },
      ),
    );
  }

  Widget _buildAccentColorsPanel() {
    return WidgetsHeader(subtitle: "Accent Color:", subtitleFontSize: 13, spacing: 10, child: _buildColorsField());
  }

  Widget _buildNotesPanel() {
    return WidgetsHeader(subtitle: "Notes:", subtitleFontSize: 13, spacing: 10, child: _buildNotesField());
  }

  Widget _buildFromTitleField() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Text("From:", style: TextStyle(fontSize: 13, color: AppTheme.textMuted)),
        const Spacer(),
        if (_compoundedProfits.isNotEmpty) ...[
          SizedBox(
            height: 20,
            child: Checkbox(
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              value: _isTakeProfit,
              onChanged: (bool? state) {
                if (!_isProcessing && state != null) {
                  setState(() {
                    _isTakeProfit = !_isTakeProfit;
                    _updateField();
                    _updateTableState();
                  });
                }
              },
            ),
          ),
          const Text("Take profit", style: TextStyle(fontSize: 12, height: 1.0, leadingDistribution: TextLeadingDistribution.even)),
        ],
      ],
    );
  }

  Widget _buildFromAmountField() {
    return WidgetsFieldsAmount(
      title: 'Amount',
      helperText: 'e.g., 10.5',
      enabled: !_isProcessing && _isCustomAmount,
      suffixText: !_isCustomAmount && (!selectableHasSelectedRows() || _fromAmount == CoreDecimal.zero) ? "" : _selectedSymbol,
      useMax: _maxAmount,
      controller: fromController,
      allowClean: _isCustomAmount,
      allowMax: _isCustomAmount,
      allowCopy: _isCustomAmount,
      allowRate: false,
      allowMode: true,
      modeText: _isCustomAmount ? "Use auto amount" : "Use custom amount",
      disposeController: false,
      onChanged: (value) {
        if (!_isCustomAmount) return;
        setState(() {
          _fromAmount = CoreDecimal.tryParse(value, fallback: CoreDecimal.zero)!.toDecimalAdaptiveRounding();
          _updateTableState();
        });
      },
      onModeChange: () => setState(() {
        _isCustomAmount = !_isCustomAmount;
        _updateField();
        _updateTableState();
      }),
    );
  }

  Widget _buildRatesAmountField() {
    return WidgetsFieldsAmount(
      key: Key("rate_field"),
      title: 'Rate',
      helperText: 'e.g., 10.5',
      enabled: !_isProcessing,
      allowReverse: true,
      allowRate: rateableAllow,
      controller: rateController,
      disposeController: false,
      onRetrievingRate: (void Function(String value, String helperText) updateState) {
        // Store the callback to act as promise contract!
        rateableStateUpdater = updateState;
        rateableStateUpdater?.call("", "Retrieving rate...");
        rateableGetRate(reversed: _isReversed);
      },
      onChanged: (value) {
        // Nullify the promise contract!
        rateableStateUpdater = null;

        if (_debounce?.isActive ?? false) _debounce!.cancel();

        if (value != rateableAmount) {
          _debounce = Timer(Duration(milliseconds: 100), () {
            setState(() {
              rateableAmount = value;
              _updateResult(rateableAmount);
              _updateTableState();
            });
          });
        }
      },
      onReversing: () => setState(() {
        _isReversed = !_isReversed;
        rateableAmount = rateableParseToString(rateableAmount!, reverse: true);
        _updateResult(rateableAmount);
      }),
    );
  }

  Widget _buildCoinSelectField() {
    return WidgetsFieldsCryptoSearch(
      labelText: 'Coin',
      initialValue: null,
      enabled: !_isProcessing,
      onSelected: (id) => setState(() {
        rateableTarget = id;
        _updateTableState();
      }),
    );
  }

  Widget _buildNotesField() {
    return WidgetsFieldsTextarea(
      title: 'Trading Notes',
      helperText: 'Add notes..',
      enabled: !_isProcessing,
      maxLines: 3,
      onChanged: (value) => _noteEntry = value,
    );
  }

  Widget _buildColorsField() {
    return WidgetsFieldsAccentColors(enabled: !_isProcessing, onChange: (value) => _accentColor = value);
  }

  Widget _buildResultAmountField() {
    return WidgetsHeader(
      subtitle: "Result:",
      subtitleFontSize: 13,
      spacing: 10,
      child: WidgetsFieldsAmount(
        title: 'Amount',
        suffixText: rateableTarget != null ? cryptoController.getSymbol(rateableTarget!) ?? "" : "",
        helperText: "",
        controller: toController,
        disposeController: false,
        enabled: !_isProcessing,
        onChanged: (value) {
          _toAmount = CoreDecimal.tryParse(value, fallback: CoreDecimal.zero)!.toDecimalAdaptiveRounding();
          _updateRate(value);
          _updateTableState();
          setState(() {});
        },
      ),
    );
  }

  Widget _buildActionButton() {
    return Padding(
      padding: const EdgeInsets.only(top: 15.0, bottom: 5),
      child: Wrap(
        direction: Axis.horizontal,
        runSpacing: 20,
        spacing: 10,
        runAlignment: WrapAlignment.center,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          WidgetsButtonsAction(
            label: txs.isNotEmpty ? 'Cancel' : 'Close',
            onPressed: (_) => Navigator.pop(context),
            evaluator: (s) {
              _isProcessing ? s.disable() : s.normal();
            },
          ),
          if (txs.isNotEmpty)
            WidgetsDialogsAlert(
              label: "Trade",
              padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
              filledMode: true,
              dialogTitle: "Trade Confirmation",
              dialogMessage: "This action cannot be undone.",
              dialogCancelLabel: "Cancel",
              dialogConfirmLabel: "Trade",
              showMessage: false,
              initialState: WidgetsButtonActionState.action,
              tooltip: "Trade all selected transactions",
              evaluator: (s) {
                if (_isProcessing) {
                  s.progress();
                  return;
                }
                if (selectableHasSelectedRows()) {
                  s.action();
                } else {
                  s.disable();
                }
              },
              actionCompleteCallback: _handleSave,
            ),
        ],
      ),
    );
  }

  Widget _buildSwitch() {
    return Row(
      spacing: 6,
      children: [
        const Text("Trading Transactions", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
        const Spacer(),
        WidgetsButtonsAction(
          icon: Icons.note_add,
          iconSize: 14,
          padding: const EdgeInsets.all(10),
          minimumSize: const Size(40, 40),
          tooltip: _showNotes ? "Hide notes" : "Show Notes",
          onPressed: (s) {
            setState(() {
              _showNotes = !_showNotes;
            });

            if (_showNotes) {
              s.action();
            } else {
              s.normal();
            }
          },
          evaluator: (s) => _isProcessing
              ? s.disable()
              : _showNotes
              ? s.action()
              : s.normal(),
        ),
      ],
    );
  }

  void _updateTableState() {
    _targetSymbol = rateableTarget != null ? cryptoController.getSymbol(rateableTarget!) ?? "" : "";
    _showAmount = _targetSymbol.isNotEmpty && _toAmount > CoreDecimal.zero && _fromAmount > CoreDecimal.zero;

    tableBuildColumns();
    tablePopulateData();
  }

  void _updateField() {
    final stxs = _getSelectedTransactions();
    _maxAmount = _isTakeProfit
        ? stxs
              .fold<CoreDecimal>(CoreDecimal.zero, (sum, tx) => (sum + (_compoundedProfits[tx.uuid] ?? CoreDecimal.zero)))
              .toDecimalAdaptiveRounding()
        : _calc.totalActiveBalance(stxs).toDecimalAdaptiveRounding();

    if (!_isCustomAmount) {
      _fromAmount = _isTakeProfit
          ? stxs
                .fold<CoreDecimal>(CoreDecimal.zero, (sum, tx) => (sum + (_compoundedProfits[tx.uuid] ?? CoreDecimal.zero)))
                .toDecimalAdaptiveRounding()
          : _calc.totalActiveBalance(stxs).toDecimalAdaptiveRounding();
      fromController.text = selectableHasSelectedRows() && _fromAmount != CoreDecimal.zero
          ? _fromAmount.toStringFormatted(smartDecimal: false, maxDecimals: 18)
          : "No transaction selected";
    }
  }

  void _updateCompoundedProfits() {
    _compoundedProfits.clear();
    if (txs.isEmpty) return;
    for (final tx in txs) {
      final profit = txController.getTotalCompoundedGain(tx);
      if (profit > CoreDecimal.zero) {
        _compoundedProfits[tx.uuid] = profit;
      }
    }
  }

  void _updateRate(String totalAmount) {
    final CoreDecimal entryRate = rateableAmount == null
        ? CoreDecimal.zero
        : rateableParseToCoreDecimal(rateableAmount!, reverse: _isReversed);

    final checkValue = (_fromAmount * entryRate);
    final amount = rateableParseToCoreDecimal(totalAmount);

    if (checkValue != amount) {
      final newRate = _fromAmount.sign <= 0 ? CoreDecimal.zero : (amount / _fromAmount);
      rateableAmount = (newRate <= CoreDecimal.zero)
          ? null
          : rateableParseToString(newRate.toStringAdaptiveRounding(maxDecimals: 18), reverse: _isReversed);

      rateController.text = rateableAmount ?? "";
    }
  }

  void _updateResult(String? rateText) {
    final CoreDecimal entryRate = rateableParseToCoreDecimal(rateText ?? "", reverse: _isReversed);
    _toAmount = (_fromAmount * entryRate).toDecimalAdaptiveRounding();

    toController.text = _toAmount <= CoreDecimal.zero ? "" : _toAmount.toStringFormatted(smartDecimal: false, maxDecimals: 18);
  }

  void _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final stxs = _getSelectedTransactions();
    if (stxs.isEmpty) {
      logln("Refused to process no selected txs");
      return;
    }

    if (!_validate(stxs)) {
      logln("Refused to process invalid data");
      return;
    }

    if (rateableTarget == null) {
      logln("Refused to process invalid data: no valid coin id");
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    final allocations = _resolveAllocations(stxs);
    final accentColor = _accentColor?.toARGB32().toRadixString(16).padLeft(8, '0') ?? "";

    final ops = TransactionsBatchOps();

    for (final tx in stxs) {
      final sourceAmount = allocations.from[tx.uuid] ?? CoreDecimal.zero;
      final amount = allocations.to[tx.uuid] ?? CoreDecimal.zero;
      if (sourceAmount <= CoreDecimal.zero || amount <= CoreDecimal.zero) continue;

      bool cp = _isTakeProfit;
      TransactionsModel? parent = _isTakeProfit
          ? TransactionsHelper.getCloseTargetParent(tx, txsMap: txController.getIndexedRootMap()[tx.rid] ?? txController.getIndexedMap())
          : tx;

      if (_isTakeProfit && tx.profitAmount != CoreDecimal.zero && tx.profitAmount >= sourceAmount) {
        cp = false;
        parent = tx;
      }

      if (parent == null) {
        continue;
      }

      final meta = Map<String, dynamic>.from(tx.meta);
      if (_noteEntry != null) meta['trading_notes'] = _noteEntry;
      if (accentColor.isNotEmpty) meta['accent_color'] = accentColor;

      TransactionsModel? child;
      try {
        child = TransactionsModel(
          tid: txController.generateId(),
          rid: parent.isRoot ? parent.tid : parent.rid,
          pid: parent.tid,
          srId: parent.rrId,
          srAmount: sourceAmount,
          rrId: rateableTarget!,
          rrAmount: amount,
          balance: amount,
          status: TransactionStatus.active.index,
          timestamp: CoreUtils.dateToTimestamp(DateTime.now()),
          closable: false,
          meta: meta,
        );
      } on CoreBaseException catch (e) {
        widgetsNotifyError(e.userMessage);
      } catch (e) {
        widgetsNotifyError(e.toString());
      }

      if (child == null) {
        setState(() {
          _isExiting = false;
          _isProcessing = false;
        });
        return;
      }

      if (cp) {
        ops.close(tx, tag: tx);
      }
      ops.add(child, tag: tx);
    }

    await txController.batchOperation(ops);

    // Special batch case for trade only.
    final fm = txController.getIndexedMap();
    final ds = <String>{};

    for (final etx in ops.succeededTags<TransactionsModel>()) {
      final ntx = fm[etx.tid];
      if (ntx == null || !ntx.isTradable) {
        ds.add(etx.uuid);
      }
    }

    final ntxs = <TransactionsModel>[];
    for (final etx in txs) {
      final ntx = fm[etx.tid];

      if (ntx == null || !ntx.isTradable) {
        ds.add(etx.uuid);
        continue;
      }

      ntxs.add(ntx);
    }

    if (ds.isNotEmpty) {
      selectableSetRowsSelected(ds, false, refresh: false);
    }

    txs = ntxs;

    if (ops.isAllSuccess) {
      if (ops.isEmpty) {
        widgetsNotifyError("Failed to process transactions.");
      } else if (txs.isNotEmpty) {
        widgetsNotifySuccess("Trade completed successfully.");
      }
    } else {
      logln(ops.failedMessages.join('\n'));
      widget.onSave?.call(ops.toException(AppErrorCode.batchOpsFailed, "Failed to trade some of the transactions."));
    }

    if (txs.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onSave?.call(null);
      });
      return;
    }

    _isExiting = false;
    _isProcessing = false;

    _updateCompoundedProfits();
    if (_compoundedProfits.isEmpty && _isTakeProfit) {
      _isTakeProfit = false;
    }

    _formKey.currentState?.reset();

    _toAmount = CoreDecimal.zero;
    _fromAmount = CoreDecimal.zero;

    rateableAmount = null;
    rateableTarget = null;

    _updateTableState();
    _updateField();

    if (_isCustomAmount) {
      _fromAmount = CoreDecimal.zero;
      fromController.text = "";
    }

    setState(() {});
  }

  bool _validate(List<TransactionsModel> txs) {
    if (_fromAmount <= CoreDecimal.zero || _toAmount <= CoreDecimal.zero) {
      return false;
    }

    if (rateableParseToCoreDecimal(rateableAmount!, reverse: _isReversed) <= CoreDecimal.zero) {
      return false;
    }

    if (_isTakeProfit) {
      return _fromAmount <=
          txs
              .fold<CoreDecimal>(CoreDecimal.zero, (sum, tx) => sum + (_compoundedProfits[tx.uuid] ?? CoreDecimal.zero))
              .toDecimalAdaptiveRounding();
    } else {
      return _fromAmount <= _calc.totalActiveBalance(txs).toDecimalAdaptiveRounding();
    }
  }

  List<TransactionsModel> _getSelectedTransactions() {
    final stxs = [...txs];
    if (_isTakeProfit) {
      stxs.retainWhere((tx) => _compoundedProfits[tx.uuid] != null);
    }

    final selectedTxIds = selectableGetSelectedRows();
    stxs.retainWhere((tx) => selectedTxIds.contains(tx.uuid) && (tx.isActive || tx.isPartial));

    return stxs;
  }

  ({Map<String, CoreDecimal> from, Map<String, CoreDecimal> to}) _resolveAllocations(List<TransactionsModel> txs) {
    if (_isTakeProfit) {
      return (
        from: _calc.spreadByWeights(_fromAmount, txs, _compoundedProfits),
        to: _calc.spreadByWeights(_toAmount, txs, _compoundedProfits),
      );
    }

    return (from: _calc.spreadAmount(_fromAmount, txs), to: _calc.spreadAmount(_toAmount, txs));
  }
}
