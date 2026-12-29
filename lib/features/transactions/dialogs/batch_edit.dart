import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/exceptions.dart';
import '../../../core/abstracts/exceptions.dart';
import '../../../core/locator.dart';
import '../../../mixins/selectable_table.dart';
import '../../../mixins/state.dart';
import '../../../mixins/table.dart';
import '../../../widgets/async_loader.dart';
import '../../../widgets/buttons/action.dart';
import '../../../widgets/dialogs/alert.dart';
import '../../../widgets/fields/accent_colors.dart';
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
import '../controller.dart';
import '../model.dart';

class TransactionsDialogsBatchEdit extends StatefulWidget {
  final List<TransactionsModel>? transactions;
  final void Function(Object? error)? onSave;

  const TransactionsDialogsBatchEdit({super.key, required this.onSave, this.transactions});

  @override
  State<TransactionsDialogsBatchEdit> createState() => _TransactionsDialogsBatchEditState();
}

class _TransactionsDialogsBatchEditState extends State<TransactionsDialogsBatchEdit>
    with
        MixinsState,
        MixinsTable<TransactionsDialogsBatchEdit, TransactionsModel>,
        MixinsSelectableTable<TransactionsDialogsBatchEdit, TransactionsModel> {
  CryptosController get crxController => CoreLocator.get<CryptosController>();
  TransactionsController get txController => CoreLocator.get<TransactionsController>();

  final _formKey = GlobalKey<FormState>();

  late List<TransactionsModel> txs;

  Color? _accentColor;
  String? _noteEntry;

  bool _isProcessing = false;
  bool _isExiting = false;

  Timer? _debounce;

  @override
  double get tableHeightOffset => 360;

  @override
  double get tableHeadingHeightOffset => 0;

  final ScrollController tableScrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    final source = widget.transactions;
    final filtered = <TransactionsModel>[];
    final selectedUuids = <String>[];

    if (source != null) {
      for (var i = 0; i < source.length; i++) {
        final tx = source[i];
        if (!txController.isUpdatable(tx)) continue;

        filtered.add(tx);
        selectedUuids.add(tx.uuid);

        if (_noteEntry == null && tx.meta['group_notes'] != null) {
          _noteEntry = tx.meta['group_notes'];
        }

        if (_accentColor == null && tx.meta['accent_color'] != null) {
          final parsed = int.tryParse(tx.meta['accent_color'].toString(), radix: 16);
          if (parsed != null) _accentColor = Color(parsed);
        }
      }
    }

    txs = filtered;
    selectableSetRowsSelected(selectedUuids, true, refresh: false);

    tablePopulateData();
    tableBuildColumns();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    tableScrollController.dispose();
    super.dispose();
  }

  List<TransactionsModel> tablePopulateData() {
    tableData = txs;
    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    if (tableColumns.isEmpty) {
      tableColumns = [
        WidgetsTableColumn(label: const Text('Date '), fixedWidth: 100),
        WidgetsTableColumn(label: const Text('Transactions ')),
        WidgetsTableColumn(label: const Text('Balance ')),
        WidgetsTableColumn(label: const Text('Status '), fixedWidth: 140),
      ];
    }
    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(TransactionsModel tx) {
    final sourceSymbol = crxController.getSymbol(tx.srId) ?? 'Unknown Coin';
    final resultSymbol = crxController.getSymbol(tx.rrId) ?? 'Unknown Coin';

    return WidgetsTableRow(
      selected: selectableIsSelected(tx.uuid),
      onSelectChanged: (v) {
        selectableSetSelected(tx.uuid, v!);
      },
      cells: [
        WidgetsWithTooltip(WidgetsTextSelectable(tx.timestampAsFormattedDate), tx.noteText, tx.meta['accent_color']),
        WidgetsTextSelectable('${tx.srAmountTextRaw} $sourceSymbol → ${tx.rrAmountTextRaw} $resultSymbol'),
        WidgetsTextSelectable('${tx.balanceTextRaw} $resultSymbol'),
        Text(tx.statusText),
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
        childBuilder: (rows, hController) => WidgetsTable(
          vController: tableScrollController,
          hController: hController,
          showCheckbox: true,
          minWidth: 800,
          empty: const Center(
            child: Text("No transactions available", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          ),
          isAllSelected: selectableHasSelectedRows,
          onSelectAll: selectableOnSelectAll(() => tableData.map((tx) => tx.uuid)),
          columns: tableColumns,
          rows: rows,
        ),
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
        constraints: const BoxConstraints(maxWidth: 1200),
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
                      if (txs.isNotEmpty) const Text("Editing Transactions", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
                      if (txs.isNotEmpty) _buildForm(),
                      if (txs.isNotEmpty) tableBuild(),
                      if (txs.isEmpty) const Text("No transactions to edit", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
                      _buildButton(),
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
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [
                Flexible(flex: 2, child: _buildNotesPanel()),
                Flexible(flex: 2, child: _buildAccentColorsPanel()),
              ],
            );
          } else {
            return Column(spacing: 16, children: [_buildAccentColorsPanel(), _buildNotesPanel()]);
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

  Widget _buildNotesField() {
    return WidgetsFieldsTextarea(
      title: 'Group Notes',
      helperText: 'Add notes..',
      maxLines: 3,
      initialValue: _noteEntry,
      enabled: !_isProcessing,
      onChanged: (value) {
        _noteEntry = value;
      },
    );
  }

  Widget _buildColorsField() {
    return WidgetsFieldsAccentColors(
      initialValue: _accentColor,
      enabled: !_isProcessing,
      onChange: (value) {
        _accentColor = value;
      },
    );
  }

  Widget _buildButton() {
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
              label: "Update",
              padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
              filledMode: true,
              dialogTitle: "Update Confirmation",
              dialogMessage: "This action is irreversible and will override any existing note and accents",
              dialogCancelLabel: "Cancel",
              dialogConfirmLabel: "Update",
              showMessage: false,
              initialState: WidgetsButtonActionState.action,
              tooltip: "Update all selected transactions",
              evaluator: (s) {
                if (_isProcessing) {
                  s.progress();
                  return;
                }
                selectableHasSelectedRows() ? s.action() : s.disable();
              },
              actionCompleteCallback: _handleSave,
            ),
        ],
      ),
    );
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final sids = selectableGetSelectedRows();
    final stxs = txs.where((tx) => sids.contains(tx.uuid)).toList();
    if (stxs.isEmpty) return;

    setState(() => _isProcessing = true);

    final ops = TransactionsBatchOps();
    for (final tx in stxs) {
      TransactionsModel? updated;
      try {
        updated = tx.copyWith(
          meta: {
            ...tx.meta,
            if (_noteEntry != null) 'group_notes': _noteEntry,
            if (_accentColor != null) 'accent_color': _accentColor!.toARGB32().toRadixString(16).padLeft(8, '0'),
          },
        );
      } on CoreBaseException catch (e) {
        widgetsNotifyError(e.userMessage);
      } catch (e) {
        widgetsNotifyError(e.toString());
      }

      if (updated == null) {
        setState(() {
          _isExiting = false;
          _isProcessing = false;
        });
        return;
      }

      ops.update(updated, tag: tx);
    }

    await txController.batchOperation(ops);

    for (final tx in ops.succeededTags<TransactionsModel>()) {
      txs.remove(tx);
    }

    if (ops.isAllSuccess) {
      if (txs.isNotEmpty) widgetsNotifySuccess("Updating transactions completed successfully.");
    } else {
      widget.onSave?.call(
        ops.toException(AppErrorCode.batchOpsFailed, 'Unable to edit the selected transactions. Please check their status and try again.'),
      );
    }

    if (txs.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onSave?.call(null);
      });
      return;
    }

    for (final tx in ops.succeededTags<TransactionsModel>()) {
      selectableSetSelected(tx.uuid, false, refresh: false);
    }

    _isExiting = false;
    _isProcessing = false;
    tablePopulateData();

    setState(() {});
  }
}
