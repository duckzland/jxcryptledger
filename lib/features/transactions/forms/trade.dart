import 'package:material_ui/material_ui.dart';

import '../../../app/exceptions.dart';
import '../../../app/theme.dart';
import '../../../core/decimal.dart';
import '../../../core/locator.dart';
import '../../../core/utils.dart';
import '../../../widgets/buttons/action.dart';
import '../../../widgets/fields/amount.dart';
import '../../../widgets/fields/accent_colors.dart';
import '../../../widgets/fields/datepicker.dart';
import '../../../widgets/fields/textarea.dart';
import '../../../widgets/fields/crypto_search.dart';
import '../../../widgets/header.dart';
import '../../cryptos/controller.dart';
import '../calculations.dart';
import '../controller.dart';
import '../helper.dart';
import '../model.dart';

class TransactionFormTrade extends StatefulWidget {
  final void Function(Object? error, TransactionsModel? tx)? onSave;
  final TransactionsModel? initialData;
  final TransactionsModel? parent;

  const TransactionFormTrade({super.key, required this.onSave, this.initialData, this.parent});

  @override
  State<TransactionFormTrade> createState() => _TransactionFormTradeState();
}

class _TransactionFormTradeState extends State<TransactionFormTrade> {
  CryptosController get _cryptoController => CoreLocator.getit<CryptosController>();
  TransactionsController get _txController => CoreLocator.getit<TransactionsController>();

  final _calc = TransactionCalculation();

  int? _selectedRrId;
  DateTime? _selectedDate;
  String? _srAmount;
  String? _rrAmount;
  String? _noteEntry;
  String? _parentNote;
  String? _groupNote;
  Color? _accentColor;

  bool _isTakeProfit = false;
  CoreDecimal _compoundedProfit = CoreDecimal.zero;

  final _formKey = GlobalKey<FormState>();

  bool get isRoot {
    final tx = widget.initialData;
    return tx != null && tx.isRoot;
  }

  bool get isLeaf => !isRoot;
  bool get isActive => widget.initialData?.statusEnum == TransactionStatus.active;

  String generateTid() => _txController.generateId();

  @override
  void initState() {
    super.initState();

    if (widget.initialData != null && widget.initialData!.isRoot) {
      _parentNote = widget.initialData!.meta['purchase_notes'];
    }

    if (widget.initialData != null && widget.initialData!.isLeaf) {
      _parentNote = widget.initialData!.meta['trading_notes'];
    }

    if (widget.initialData != null) {
      _groupNote = widget.initialData!.meta['group_notes'];
    }

    if (widget.initialData != null) {
      _compoundedProfit = _calc
          .totalCompoundedProfitLoss(
            widget.initialData!,
            txsMap: _txController.getIndexedRootMap()[widget.initialData!.pid] ?? _txController.getIndexedMap(),
          )
          .toDecimalAdaptiveRounding();
    }

    _selectedRrId = null;
    _selectedDate = DateTime.now();
    _srAmount = null;
    _rrAmount = null;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: EdgeInsets.all(24),
      constraints: BoxConstraints(maxWidth: 1600),
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 30,
              children: [
                _buildTitle(),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth > 900) {
                      return Column(
                        spacing: 30,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 16,
                            children: [
                              SizedBox(width: 260, child: _buildDatePanel()),

                              Expanded(child: _buildFromPanel()),

                              Column(children: const [SizedBox(height: 42), Icon(Icons.arrow_forward, size: 24)]),

                              Expanded(child: _buildToPanel()),
                            ],
                          ),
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
                      return Column(
                        spacing: 30,
                        children: [_buildDatePanel(), _buildFromPanel(), _buildToPanel(), _buildAccentColorsPanel(), _buildNotesPanel()],
                      );
                    }
                  },
                ),
                _buildButtonPanel(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDatePanel() {
    return WidgetsHeader(subtitle: "On Date:", subtitleFontSize: 13, spacing: 10, child: _buildTimestampField());
  }

  Widget _buildFromPanel() {
    return WidgetsHeader(spacing: 10, children: [_buildFromTitleField(), _buildSourceAmountField()]);
  }

  Widget _buildToPanel() {
    return WidgetsHeader(
      subtitle: "To:",
      subtitleFontSize: 13,
      spacing: 10,
      child: Row(
        spacing: 12,
        children: [
          Flexible(flex: 2, child: _buildResultAmountField()),
          Flexible(flex: 2, child: _buildResultCryptoField()),
        ],
      ),
    );
  }

  Widget _buildNotesPanel() {
    return WidgetsHeader(subtitle: "Notes:", subtitleFontSize: 13, spacing: 10, child: _buildNotesField());
  }

  Widget _buildAccentColorsPanel() {
    return WidgetsHeader(subtitle: "Accent Color:", subtitleFontSize: 13, spacing: 10, child: _buildColorsField());
  }

  Widget _buildButtonPanel() {
    return _buildButtons();
  }

  Widget _buildTitle() {
    return Text('Trade Crypto', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18));
  }

  Widget _buildFromTitleField() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text("From:", style: TextStyle(fontSize: 13, color: AppTheme.textMuted)),
        Spacer(),
        if (_compoundedProfit > CoreDecimal.zero) ...[
          SizedBox(
            height: 20,
            child: Checkbox(
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              value: _isTakeProfit,
              onChanged: (bool? state) {
                setState(() {
                  _isTakeProfit = state!;
                });
              },
            ),
          ),
          const Text("Take profit", style: TextStyle(fontSize: 12, height: 1.0, leadingDistribution: TextLeadingDistribution.even)),
        ],
      ],
    );
  }

  Widget _buildSourceAmountField() {
    final data = widget.initialData;
    final balance = data?.balance ?? CoreDecimal.zero;
    final rrid = data?.rrId ?? 0;
    final symbol = _cryptoController.getSymbol(rrid);

    return WidgetsFieldsAmount(
      title: 'Amount',
      helperText: 'Max: ${data?.srAmountTextRaw ?? "0.0"}',
      useMax: _isTakeProfit ? _compoundedProfit : balance,
      suffixText: symbol,
      onChanged: (value) {
        _srAmount = value;
      },
    );
  }

  Widget _buildResultAmountField() {
    return WidgetsFieldsAmount(
      title: 'Amount',
      helperText: 'e.g., 10.5',
      onChanged: (value) {
        _rrAmount = value;
      },
    );
  }

  Widget _buildResultCryptoField() {
    return WidgetsFieldsCryptoSearch(
      labelText: 'Coin',
      initialValue: _selectedRrId,
      onSelected: (id) => setState(() => _selectedRrId = id),
    );
  }

  Widget _buildNotesField() {
    const divider = Divider(height: 1, thickness: 1);
    return Column(
      spacing: 10,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_parentNote != null && _parentNote!.isNotEmpty) ...[Text(_parentNote!), divider],

        if (_groupNote != null && _groupNote!.isNotEmpty) ...[Text(_groupNote!), divider],

        WidgetsFieldsTextarea(
          title: 'New Trading Notes',
          helperText: 'Add trade-specific notes...',
          onChanged: (value) {
            setState(() => _noteEntry = value);
          },
        ),
      ],
    );
  }

  Widget _buildColorsField() {
    return WidgetsFieldsAccentColors(
      onChange: (value) {
        setState(() => _accentColor = value);
      },
    );
  }

  Widget _buildTimestampField() {
    TransactionsModel tx = widget.initialData!;

    final DateTime localParent = DateTime.fromMicrosecondsSinceEpoch(tx.sanitizedTimestamp, isUtc: true).toLocal();
    final DateTime firstDate = DateTime(localParent.year, localParent.month, localParent.day);

    return WidgetsFieldsDatepicker(
      labelText: 'Date',
      initialDate: DateTime.now(),
      firstDate: firstDate,
      lastDate: DateTime.now(),
      onSelected: (date) => setState(() => _selectedDate = date),
    );
  }

  Widget _buildButtons() {
    return Padding(
      padding: EdgeInsets.only(top: 15.0, bottom: 5),
      child: Wrap(
        direction: Axis.horizontal,
        runSpacing: 20,
        spacing: 10,
        runAlignment: WrapAlignment.center,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          WidgetsButtonsAction(label: 'Cancel', onPressed: (_) => Navigator.pop(context)),
          WidgetsButtonsAction(label: "Trade", initialState: WidgetsButtonActionState.action, onPressed: (_) => _handleSave()),
        ],
      ),
    );
  }

  void _handleSave() async {
    if (!_formKey.currentState!.validate() || widget.initialData == null) return;

    final otx = widget.initialData!;
    final sa = CoreDecimal.tryParse(_srAmount, fallback: CoreDecimal.zero)!;

    bool cp = _isTakeProfit;
    TransactionsModel? parent = _isTakeProfit
        ? TransactionsHelper.getCloseTargetParent(otx, txsMap: _txController.getIndexedRootMap()[otx.rid] ?? _txController.getIndexedMap())
        : otx;

    if (_isTakeProfit && otx.profitAmount != CoreDecimal.zero && otx.profitAmount >= sa) {
      cp = false;
      parent = otx;
    }

    if (parent == null) {
      return;
    }

    try {
      final child = TransactionsModel(
        tid: generateTid(),
        rid: _saveRidField(),
        pid: parent.tid,
        srId: parent.rrId,
        srAmount: CoreDecimal.tryParse(_srAmount, fallback: CoreDecimal.zero)!,
        rrId: _selectedRrId ?? 0,
        rrAmount: CoreDecimal.tryParse(_rrAmount, fallback: CoreDecimal.zero)!,
        balance: CoreDecimal.tryParse(_rrAmount, fallback: CoreDecimal.zero)!,
        status: TransactionStatus.active.index,
        timestamp: CoreUtils.dateToTimestamp(_selectedDate),
        closable: false,
        meta: _saveMetaField(),
      );

      if (cp) {
        await _txController.close(otx);
      }

      await _txController.add(child);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onSave?.call(null, child);
      });
    } on ValidationException catch (e) {
      widget.onSave?.call(e, null);
    } catch (e) {
      widget.onSave?.call(e, null);
    }
  }

  String _saveRidField() {
    final data = widget.initialData!;
    if (data.isRoot) {
      return data.tid;
    }
    return data.rid;
  }

  Map<String, dynamic> _saveMetaField() {
    final data = widget.initialData!;
    final meta = Map<String, dynamic>.from(data.meta);

    meta['trading_notes'] = _noteEntry;

    if (_accentColor != null) {
      meta['accent_color'] = _accentColor!.toARGB32().toRadixString(16).padLeft(8, '0');
    }
    return meta;
  }
}
