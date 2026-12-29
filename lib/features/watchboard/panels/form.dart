import 'package:jxledger/widgets/panel.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../widgets/fields/amount.dart';
import '../../../../widgets/fields/crypto_search.dart';
import '../../../app/exceptions.dart';
import '../../../core/decimal.dart';
import '../../../core/locator.dart';
import '../../../widgets/buttons/action.dart';
import '../../../widgets/context_menu.dart';
import '../../../widgets/header.dart';
import '../../cryptos/controller.dart';
import '../../rates/controller.dart';
import 'controller.dart';
import 'model.dart';

class PanelsForm extends StatefulWidget {
  final void Function(Object? error)? onSave;
  final PanelsModel? initialData;
  final int? initialSrId;
  final CoreDecimal? initialSrAmount;
  final int? initialRrId;
  final String? linkedToTx;

  const PanelsForm({
    super.key,
    required this.onSave,
    this.initialData,
    this.initialSrId,
    this.initialSrAmount,
    this.initialRrId,
    this.linkedToTx,
  });

  @override
  State<PanelsForm> createState() => _PanelsFormState();
}

class _PanelsFormState extends State<PanelsForm> {
  PanelsController get _tixController => CoreLocator.get<PanelsController>();
  RatesController get _rateController => CoreLocator.get<RatesController>();
  CryptosController get _cryptosController => CoreLocator.get<CryptosController>();

  int? _selectedSrId;
  int? _selectedRrId;
  int? _digit;
  int? _order;

  String? _tid;
  String? _srAmountText;
  String? _sourceSymbol;

  CoreDecimal? _rate;

  final _formKey = GlobalKey<FormState>();

  String generateTid() => _tixController.generateId();

  @override
  @override
  void initState() {
    super.initState();

    final data = widget.initialData;

    _tid = data?.tid ?? generateTid();
    _selectedSrId = widget.initialSrId ?? data?.srId;
    _selectedRrId = widget.initialRrId ?? data?.rrId;
    _digit = data?.digit ?? 6;
    _order = data?.order ?? _tixController.nextHighestOrder();
    _rate = data?.rate ?? CoreDecimal.fromInt(-9999);

    _srAmountText = CoreDecimal.tryParse((widget.initialSrAmount ?? data?.srAmount)?.toString())?.toString() ?? '';

    if (widget.linkedToTx != null || (data != null && data.isLinked)) {
      _sourceSymbol = _selectedSrId != null ? _cryptosController.getSymbol(_selectedSrId!) : "";
    }
  }

  void _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    final Map<String, dynamic> meta = {};
    final rate = _rateController.getRate(_selectedSrId!, _selectedRrId!);

    if (rate == CoreDecimal.fromInt(-9999)) {
      _rateController.queue(_selectedSrId!, _selectedRrId!);
      meta["oldRate"] = rate.toString();
    } else {
      _rate = rate;
    }

    if (widget.linkedToTx != null) {
      meta["txLink"] = widget.linkedToTx;
    }

    try {
      final model = PanelsModel(
        tid: _tid!,
        srAmount: CoreDecimal.tryParse(_srAmountText, fallback: CoreDecimal.zero)!,
        srId: _selectedSrId!,
        rrId: _selectedRrId!,
        digit: _digit!,
        rate: _rate ?? CoreDecimal.zero,
        order: _order,
        meta: meta,
      );

      await _tixController.update(model);
      widget.onSave?.call(null);
    } on ValidationException catch (e) {
      widget.onSave?.call(e);
    } catch (e) {
      widget.onSave?.call(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      constraints: const BoxConstraints(maxWidth: 1200),
      child: WidgetsPanel(
        padding: EdgeInsets.zero,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                spacing: 24,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTitle(),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth > 900) {
                        return Row(
                          spacing: 24,
                          children: [
                            Expanded(child: _buildFromPanel()),
                            Expanded(child: _buildToPanel()),
                          ],
                        );
                      } else {
                        return Column(spacing: 30, children: [_buildFromPanel(), _buildToPanel()]);
                      }
                    },
                  ),
                  _buildPrecisionPanel(),
                  _buildButtonPanel(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFromPanel() {
    final data = widget.initialData;
    final srId = widget.initialSrId;
    final linkKey = widget.linkedToTx ?? "";

    bool enabled = data == null ? srId == null : true;

    if (data?.isLinked == true) {
      final match = RegExp(r'.*?(\d+)-(\d+)$').firstMatch(linkKey);

      if (match != null) {
        if (linkKey.contains("active-screen")) {
          enabled = int.tryParse(match.group(1) ?? '0')! <= 0;
        }

        if (linkKey.contains("overview-screen")) {
          enabled = int.tryParse(match.group(2) ?? '0')! <= 0;
        }
      }
    }

    return WidgetsHeader(
      subtitle: "From:",
      subtitleFontSize: 13,
      spacing: 10,
      child: Row(
        spacing: 16,
        children: [
          Flexible(
            flex: 2,
            child: WidgetsFieldsAmount(
              title: 'Amount',
              suffixText: _sourceSymbol,
              enabled: enabled,
              helperText: 'e.g., 65000',
              initialValue: _srAmountText,
              allowClean: _sourceSymbol == null,
              allowCopy: _sourceSymbol == null,
              onChanged: (v) => _srAmountText = v,
            ),
          ),
          if (_sourceSymbol == null)
            Flexible(
              flex: 2,
              child: WidgetsFieldsCryptoSearch(
                labelText: 'Coin',
                enabled: enabled,
                initialValue: _selectedSrId,
                onSelected: (id) => setState(() => _selectedSrId = id),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildToPanel() {
    final data = widget.initialData;
    final rrId = widget.initialRrId;
    final linkKey = widget.linkedToTx ?? "";

    bool enabled = data == null ? rrId == null : true;

    if (data?.isLinked == true && linkKey.contains("active-screen")) {
      final match = RegExp(r'.*?(\d+)-(\d+)$').firstMatch(linkKey);
      enabled = int.tryParse(match?.group(2) ?? '0')! <= 0;
    }

    return WidgetsHeader(
      subtitle: "To:",
      subtitleFontSize: 13,
      spacing: 10,
      child: WidgetsFieldsCryptoSearch(
        labelText: 'Target Coin',
        enabled: enabled,
        initialValue: _selectedRrId,
        onSelected: (id) => setState(() => _selectedRrId = id),
      ),
    );
  }

  Widget _buildPrecisionPanel() {
    return WidgetsHeader(
      subtitle: "Precision Digit:",
      subtitleFontSize: 13,
      spacing: 10,
      child: TextFormField(
        contextMenuBuilder: (context, editableTextState) {
          return WidgetsContextMenu(
            anchor: editableTextState.contextMenuAnchors.primaryAnchor,
            buttonItems: editableTextState.contextMenuButtonItems,
          );
        },
        initialValue: _digit?.toString(),
        decoration: const InputDecoration(labelText: "Digit"),
        keyboardType: TextInputType.number,
        onChanged: (v) => _digit = int.tryParse(v),
      ),
    );
  }

  Widget _buildButtonPanel() {
    return _buildButtons();
  }

  Widget _buildTitle() {
    final isEdit = widget.initialData != null;
    return Text(isEdit ? 'Edit Watchboard' : 'New Watchboard', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18));
  }

  Widget _buildButtons() {
    final isEdit = widget.initialData != null;
    return Padding(
      padding: EdgeInsets.only(top: 15.0, bottom: 5),
      child: Wrap(
        direction: Axis.horizontal,
        runSpacing: 14,
        spacing: 10,
        runAlignment: WrapAlignment.center,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          WidgetsButtonsAction(label: 'Cancel', onPressed: (_) => Navigator.pop(context)),
          WidgetsButtonsAction(
            label: isEdit ? "Save" : "Create",
            initialState: WidgetsButtonActionState.action,
            onPressed: (_) => _handleSave(),
          ),
        ],
      ),
    );
  }
}
