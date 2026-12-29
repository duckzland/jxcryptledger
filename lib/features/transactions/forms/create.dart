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
import '../../../widgets/panel.dart';
import '../controller.dart';
import '../model.dart';

class TransactionFormCreate extends StatefulWidget {
  final void Function(Object? error, TransactionsModel? tx)? onSave;
  final TransactionsModel? initialData;
  final TransactionsModel? parent;

  const TransactionFormCreate({super.key, required this.onSave, this.initialData, this.parent});

  @override
  State<TransactionFormCreate> createState() => _TransactionFormCreateState();
}

class _TransactionFormCreateState extends State<TransactionFormCreate> {
  TransactionsController get _txController => CoreLocator.get<TransactionsController>();

  bool _isCapital = false;
  int? _selectedSrId;
  int? _selectedRrId;
  DateTime? _selectedDate;
  String? _srAmount;
  String? _rrAmount;
  String? _noteEntry;
  Color? _accentColor;

  final _formKey = GlobalKey<FormState>();

  String generateTid() => _txController.generateId();

  @override
  void initState() {
    super.initState();

    _selectedSrId = null;
    _selectedRrId = null;
    _selectedDate = DateTime.now();
    _srAmount = null;
    _rrAmount = null;
    _noteEntry = null;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      constraints: const BoxConstraints(maxWidth: 1600),
      child: WidgetsPanel(
        padding: EdgeInsets.zero,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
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
                                if (!_isCapital) Column(children: const [SizedBox(height: 42), Icon(Icons.arrow_forward, size: 24)]),
                                if (!_isCapital) Expanded(child: _buildToPanel()),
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
                          children: [
                            _buildDatePanel(),
                            _buildFromPanel(),
                            if (!_isCapital) _buildToPanel(),
                            _buildAccentColorsPanel(),
                            _buildNotesPanel(),
                          ],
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
      ),
    );
  }

  Widget _buildDatePanel() {
    return WidgetsHeader(subtitle: "On Date:", subtitleFontSize: 13, spacing: 10, child: _buildTimestampField());
  }

  Widget _buildFromPanel() {
    return WidgetsHeader(
      spacing: 10,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text("From:", style: TextStyle(fontSize: 13, color: AppTheme.textMuted)),
            const Spacer(),
            SizedBox(
              height: 20,
              child: Checkbox(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                value: _isCapital,
                onChanged: (v) => setState(() => _isCapital = v!),
              ),
            ),
            const Text("Set as capital", style: TextStyle(fontSize: 12, height: 1.0, leadingDistribution: TextLeadingDistribution.even)),
          ],
        ),
        Row(
          spacing: 12,
          children: [
            Flexible(flex: 2, child: _buildSourceAmountField()),
            Flexible(flex: 2, child: _buildSourceCryptoField()),
          ],
        ),
      ],
    );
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
    return Text('New Transaction', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18));
  }

  Widget _buildSourceAmountField() {
    return WidgetsFieldsAmount(title: 'Amount', helperText: 'e.g., 1.5', onChanged: (value) => _srAmount = value);
  }

  Widget _buildSourceCryptoField() {
    return WidgetsFieldsCryptoSearch(labelText: 'Coin', initialValue: null, onSelected: (id) => _selectedSrId = id);
  }

  Widget _buildResultAmountField() {
    return WidgetsFieldsAmount(title: 'Amount', helperText: 'e.g., 10.5', onChanged: (value) => _rrAmount = value);
  }

  Widget _buildResultCryptoField() {
    return WidgetsFieldsCryptoSearch(labelText: 'Coin', initialValue: null, onSelected: (id) => _selectedRrId = id);
  }

  Widget _buildNotesField() {
    return WidgetsFieldsTextarea(title: 'Purchase Notes', helperText: 'Add notes..', onChanged: (value) => _noteEntry = value);
  }

  Widget _buildColorsField() {
    return WidgetsFieldsAccentColors(onChange: (value) => _accentColor = value);
  }

  Widget _buildTimestampField() {
    final currentDate = DateTime.now();

    return WidgetsFieldsDatepicker(
      labelText: 'Date',
      initialDate: currentDate,
      firstDate: DateTime(2000),
      lastDate: currentDate,
      onSelected: (date) => _selectedDate = date,
    );
  }

  Widget _buildButtons() {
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
          WidgetsButtonsAction(label: 'Cancel', onPressed: (_) => Navigator.pop(context)),
          WidgetsButtonsAction(label: "Create New", initialState: WidgetsButtonActionState.action, onPressed: (_) => _handleSave()),
        ],
      ),
    );
  }

  void _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      if (_isCapital) {
        _rrAmount = _srAmount;
        _selectedRrId = _selectedSrId;
      } else {
        if (_rrAmount == _srAmount && _selectedRrId == _selectedSrId) {
          throw ValidationException(
            AppErrorCode.txBasicSrIdEqualsRrId,
            "srId must not equal rrId (srId=$_selectedSrId, rrId=$_selectedRrId).",
            "Source and target coin must be different.",
          );
        }
      }

      final meta = {'purchase_notes': _noteEntry};
      if (_accentColor != null) {
        meta['accent_color'] = _accentColor!.toARGB32().toRadixString(16).padLeft(8, '0');
      }

      final tx = TransactionsModel(
        tid: generateTid(),
        rid: '0',
        pid: '0',
        srId: _selectedSrId ?? 0,
        srAmount: CoreDecimal.tryParse(_srAmount, fallback: CoreDecimal.zero)!,
        rrId: _selectedRrId ?? 0,
        rrAmount: CoreDecimal.tryParse(_rrAmount, fallback: CoreDecimal.zero)!,
        balance: CoreDecimal.tryParse(_rrAmount, fallback: CoreDecimal.zero)!,
        status: TransactionStatus.active.index,
        timestamp: CoreUtils.dateToTimestamp(_selectedDate),
        closable: true,
        meta: meta,
      );

      await _txController.add(tx);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onSave?.call(null, tx);
      });
    } on ValidationException catch (e) {
      widget.onSave?.call(e, null);
    } catch (e) {
      widget.onSave?.call(e, null);
    }
  }
}
