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
import '../../../widgets/fields/crypto_search.dart';
import '../../../widgets/fields/textarea.dart';
import '../../../widgets/header.dart';
import '../../../widgets/panel.dart';
import '../../cryptos/controller.dart';
import '../controller.dart';
import '../model.dart';

class TransactionFormEdit extends StatefulWidget {
  final void Function(Object? error, TransactionsModel? tx)? onSave;
  final TransactionsModel? initialData;
  final TransactionsModel? parent;

  const TransactionFormEdit({super.key, required this.onSave, this.initialData, this.parent});

  @override
  State<TransactionFormEdit> createState() => _TransactionFormEditState();
}

class _TransactionFormEditState extends State<TransactionFormEdit> {
  CryptosController get _cryptoController => CoreLocator.get<CryptosController>();
  TransactionsController get _txController => CoreLocator.get<TransactionsController>();

  int? _selectedSrId;
  int? _selectedRrId;
  DateTime? _selectedDate;
  String? _srAmount;
  String? _rrAmount;
  String? _noteEntry;
  String? _groupNoteEntry;
  Color? _accentColor;

  bool? _hasLeaf;
  bool _isActive = true;

  final _formKey = GlobalKey<FormState>();

  bool get isRoot {
    final tx = widget.initialData;
    return tx != null && tx.isRoot;
  }

  bool get isLeaf => !isRoot;

  bool _isCapital = false;
  bool _isEditable = true;

  String generateTid() => _txController.generateId();

  @override
  void initState() {
    super.initState();

    final data = widget.initialData!;

    _isCapital = data.isCapital;
    _isEditable = data.isEditable;
    detectLeaf(data);

    _isActive = widget.initialData?.statusEnum == TransactionStatus.active;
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
                                if (!isRoot || !_isCapital)
                                  Column(children: const [SizedBox(height: 42), Icon(Icons.arrow_forward, size: 24)]),
                                if (!isRoot || !_isCapital) Expanded(child: _buildToPanel()),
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
        isRoot
            ? Row(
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
                      mouseCursor: _isEditable ? SystemMouseCursors.click : SystemMouseCursors.basic,
                      onChanged: _isEditable
                          ? (v) => setState(() {
                              _isCapital = v!;
                              _selectedRrId = null;
                              _rrAmount = null;
                            })
                          : null,
                    ),
                  ),
                  const Text(
                    "Set as capital",
                    style: TextStyle(fontSize: 12, height: 1.0, leadingDistribution: TextLeadingDistribution.even),
                  ),
                ],
              )
            : const Text("From:", style: TextStyle(fontSize: 13, color: AppTheme.textMuted)),
        Row(
          spacing: 12,
          children: [
            Flexible(flex: 2, child: _buildSourceAmountField()),
            if (isRoot) Flexible(flex: 2, child: _buildSourceCryptoField()),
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
          if (!(!isRoot && !_isActive)) Flexible(flex: 2, child: _buildResultCryptoField()),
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
    return const Text('Edit Transaction', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18));
  }

  Widget _buildSourceAmountField() {
    String? symbol;
    final data = widget.initialData;

    if (!isRoot) {
      final srid = data?.srId ?? 0;
      symbol = _cryptoController.getSymbol(srid);
    }

    return WidgetsFieldsAmount(
      title: 'Amount',
      initialValue: data?.srAmountTextRaw.replaceAll(',', ''),
      suffixText: symbol,
      enabled: _isActive && _isEditable,
      helperText: 'e.g., 1.5',
      onChanged: (value) => _srAmount = value,
    );
  }

  Widget _buildSourceCryptoField() {
    final data = widget.initialData;

    return WidgetsFieldsCryptoSearch(
      labelText: 'Coin',
      initialValue: data?.srId,
      enabled: isRoot && _isEditable,
      onSelected: (id) => _selectedSrId = id,
    );
  }

  Widget _buildResultAmountField() {
    String? symbol;

    final data = widget.initialData;

    if (!isRoot && !_isActive) {
      final rrid = data?.rrId ?? 0;
      symbol = _cryptoController.getSymbol(rrid);
    }

    return WidgetsFieldsAmount(
      title: 'Amount',
      initialValue: data?.rrAmountTextRaw.replaceAll(',', ''),
      suffixText: symbol,
      enabled: _isEditable && (isRoot || _isActive),
      helperText: 'e.g., 10.5',
      onChanged: (value) => _rrAmount = value,
    );
  }

  Widget _buildResultCryptoField() {
    final data = widget.initialData;

    return WidgetsFieldsCryptoSearch(
      labelText: 'Coin',
      initialValue: data?.rrId,
      enabled: _isEditable && (isRoot || _isActive),
      onSelected: (id) => _selectedRrId = id,
    );
  }

  Widget _buildNotesField() {
    final data = widget.initialData!;
    final notes = isRoot ? data.meta['purchase_notes'] : data.meta['trading_notes'];
    final groupNotes = data.meta['group_notes'];
    final hasGroupNotes = groupNotes is String && groupNotes.isNotEmpty;

    return Column(
      spacing: 16,
      children: [
        WidgetsFieldsTextarea(
          title: isRoot ? 'Purchase Notes' : 'Trading Notes',
          helperText: isRoot ? 'Edit purchase notes..' : 'Edit trading notes...',
          initialValue: notes,
          maxLines: hasGroupNotes ? 3 : 4,
          onChanged: (value) => _noteEntry = value,
        ),

        if (hasGroupNotes)
          WidgetsFieldsTextarea(
            title: 'Group Notes',
            helperText: 'Edit group notes..',
            initialValue: groupNotes,
            maxLines: 2,
            onChanged: (value) => _groupNoteEntry = value,
          ),
      ],
    );
  }

  Widget _buildColorsField() {
    final data = widget.initialData;
    Color initialColor = Colors.transparent;

    if (data?.meta['accent_color'] != null) {
      final parsedColor = int.tryParse(data!.meta['accent_color'], radix: 16);
      if (parsedColor != null) {
        initialColor = Color(parsedColor);
      }
    }
    return WidgetsFieldsAccentColors(initialValue: initialColor, onChange: (value) => _accentColor = value);
  }

  Widget _buildTimestampField() {
    TransactionsModel tx = widget.initialData!;
    final initialDate = DateTime.fromMicrosecondsSinceEpoch(tx.sanitizedTimestamp, isUtc: true).toLocal();
    final hasLeaf = _hasLeaf ?? false;
    DateTime firstDate = DateTime(2000).toLocal();
    if (widget.parent != null) {
      final DateTime localParent = DateTime.fromMicrosecondsSinceEpoch(widget.parent!.sanitizedTimestamp, isUtc: true).toLocal();
      firstDate = DateTime(localParent.year, localParent.month, localParent.day);
    }

    return WidgetsFieldsDatepicker(
      labelText: 'Date',
      enabled: !hasLeaf && _isEditable,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: DateTime.now().toLocal(),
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
          WidgetsButtonsAction(label: "Update", initialState: WidgetsButtonActionState.action, onPressed: (_) => _handleSave()),
        ],
      ),
    );
  }

  void detectLeaf(TransactionsModel tx) {
    final leaf = _txController.hasLeaf(tx);
    setState(() {
      _hasLeaf = leaf;
      if (_hasLeaf!) {
        _isActive = false;
      }
    });
  }

  void _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final data = widget.initialData!;

    try {
      final srId = _saveSourceCryptoField();
      final srAmount = _saveSourceAmountField();
      final timestamp = _selectedDate != null ? CoreUtils.dateToTimestamp(_selectedDate) : data.timestamp;
      final meta = _saveMetaField();
      CoreDecimal balance = _saveBalanceField();

      int rrId = _saveResultCryptoField();
      CoreDecimal rrAmount = _saveResultAmountField();

      if (_isCapital) {
        rrAmount = srAmount;
        balance = srAmount;
        rrId = srId;
      } else {
        if (rrAmount == srAmount && rrId == srId) {
          throw ValidationException(
            AppErrorCode.txBasicSrIdEqualsRrId,
            "srId must not equal rrId (srId=$srId, rrId=$rrId).",
            "Source and target coin must be different.",
          );
        }
      }

      final tx = data.copyWith(
        srId: srId,
        srAmount: srAmount,
        rrId: rrId,
        rrAmount: rrAmount,
        balance: balance,
        timestamp: timestamp,
        meta: meta,
      );

      await _txController.update(tx);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onSave?.call(null, tx);
      });
    } on ValidationException catch (e) {
      widget.onSave?.call(e, null);
    } catch (e) {
      widget.onSave?.call(e, null);
    }
  }

  CoreDecimal _saveBalanceField() {
    final data = widget.initialData!;

    if (_rrAmount != null) {
      final proposed = CoreDecimal.tryParse(_rrAmount, fallback: CoreDecimal.zero)!;
      if (isRoot) return proposed;
      if (isLeaf && _isActive) return proposed;
    }

    return data.balance;
  }

  int _saveSourceCryptoField() {
    final data = widget.initialData!;
    if (_selectedSrId != null) {
      if (isRoot) return _selectedSrId!;
    }
    return data.srId;
  }

  CoreDecimal _saveSourceAmountField() {
    final data = widget.initialData!;
    if (_srAmount != null) {
      final proposed = CoreDecimal.tryParse(_srAmount, fallback: CoreDecimal.zero)!;
      if (isRoot) return proposed;
      if (isLeaf && _isActive) return proposed;
    }
    return data.srAmount;
  }

  int _saveResultCryptoField() {
    final data = widget.initialData!;
    if (_selectedRrId != null) {
      if (isRoot) return _selectedRrId!;
      if (isLeaf && _isActive) return _selectedRrId!;
    }
    return data.rrId;
  }

  CoreDecimal _saveResultAmountField() {
    final data = widget.initialData!;

    if (_rrAmount != null) {
      final proposed = CoreDecimal.tryParse(_rrAmount, fallback: CoreDecimal.zero)!;
      if (isRoot) return proposed;
      if (isLeaf && _isActive) return proposed;
    }

    return data.rrAmount;
  }

  Map<String, dynamic> _saveMetaField() {
    final data = widget.initialData!;
    if (_noteEntry != null || _accentColor != null) {
      final meta = Map<String, dynamic>.from(data.meta);

      if (_noteEntry != null) {
        if (isRoot) {
          meta['purchase_notes'] = _noteEntry;
        } else {
          meta['trading_notes'] = _noteEntry;
        }
      }

      if (_groupNoteEntry != null) {
        meta['group_notes'] = _groupNoteEntry;
      }

      if (_accentColor != null) {
        meta['accent_color'] = _accentColor!.toARGB32().toRadixString(16).padLeft(8, '0');
      }

      return meta;
    }

    return data.meta;
  }
}
