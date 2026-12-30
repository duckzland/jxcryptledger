import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/locator.dart';
import '../../features/cryptos/model.dart';
import '../../features/cryptos/controller.dart';
import '../../mixins/suffix.dart';
import '../context_menu.dart';
import '../notify.dart';

class WidgetsFieldsCryptoSearch extends StatefulWidget {
  final Function(int)? onSelected;
  final int? initialValue;
  final String labelText;
  final String hintText;
  final bool enabled;
  final bool allowClean;
  final bool allowCopy;

  const WidgetsFieldsCryptoSearch({
    super.key,
    this.labelText = "Crypto",
    this.hintText = "Search by name, symbol, or ID...",
    this.onSelected,
    this.initialValue,
    this.enabled = true,
    this.allowClean = true,
    this.allowCopy = true,
  });

  @override
  State<WidgetsFieldsCryptoSearch> createState() => _WidgetsFieldsCryptoSearchState();
}

class _WidgetsFieldsCryptoSearchState extends State<WidgetsFieldsCryptoSearch>
    with MixinsSuffix<WidgetsFieldsCryptoSearch>, WidgetsBindingObserver {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  late CryptosController _cryptosController;
  final GlobalKey _fieldKey = GlobalKey();

  bool get _shouldShowSuffix => widget.enabled && (widget.allowClean || widget.allowCopy);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = TextEditingController();
    _focusNode = FocusNode();
    _cryptosController = CoreLocator.get<CryptosController>();
    _cryptosController.addListener(onControllerChange);

    if (widget.initialValue != null) {
      final crypto = _cryptosController.get(widget.initialValue!.toString());
      if (crypto != null) {
        _controller.text = '${crypto.symbol} (#${crypto.uuid})';
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _focusNode.dispose();
    _cryptosController.removeListener(onControllerChange);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (_focusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void suffixOnClean() {
    _controller.text = "";
    widget.onSelected?.call(-1);
    setState(() {});
  }

  @override
  void suffixOnCopy() async {
    await Clipboard.setData(ClipboardData(text: _controller.text));
    widgetsNotifySuccess("${_controller.text} copied to clipboard");
  }

  String _formatCrypto(CryptosModel crypto) => '${crypto.symbol} (#${crypto.uuid})';

  @override
  Widget build(BuildContext context) {
    final direction = _computeDirection();

    return LayoutBuilder(
      builder: (context, constraints) {
        return RawAutocomplete<CryptosModel>(
          textEditingController: _controller,
          focusNode: _focusNode,
          optionsViewOpenDirection: direction,
          displayStringForOption: _formatCrypto,
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return const Iterable<CryptosModel>.empty();
            }
            return _cryptosController.filter(textEditingValue.text.toLowerCase());
          },
          onSelected: (CryptosModel selection) {
            _controller.text = _formatCrypto(selection);
            widget.onSelected?.call(selection.uuid);
            setState(() {});
          },
          fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
            return TextFormField(
              key: _fieldKey,
              contextMenuBuilder: (context, editableTextState) {
                return WidgetsContextMenu(
                  anchor: editableTextState.contextMenuAnchors.primaryAnchor,
                  buttonItems: editableTextState.contextMenuButtonItems,
                );
              },
              enabled: widget.enabled,
              controller: controller,
              focusNode: focusNode,
              validator: _validateFromText,
              onChanged: (_) => setState(() {}),
              onFieldSubmitted: (_) => onFieldSubmitted(),
              decoration: InputDecoration(
                labelText: widget.labelText,
                hintText: widget.hintText,
                suffixIcon: _shouldShowSuffix
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (widget.allowCopy && _controller.text != "") suffixIconCopy('Copy to clipboard'),
                          if (widget.allowClean && _controller.text != "") suffixIconClean('Reset selection'),
                          const SizedBox(width: 6),
                        ],
                      )
                    : null,
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            final currentDirection = _computeDirection();

            return Align(
              alignment: currentDirection == OptionsViewOpenDirection.up ? Alignment.bottomLeft : Alignment.topLeft,
              child: Container(
                padding: AppTheme.menuPadding,
                decoration: AppTheme.contextMenuDecoration,
                constraints: BoxConstraints(maxHeight: 250, maxWidth: constraints.maxWidth),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: options.length,
                    itemBuilder: (context, index) {
                      final suggestion = options.elementAt(index);
                      final bool highlight = AutocompleteHighlightedOption.of(context) == index;

                      return Builder(
                        builder: (itemContext) {
                          if (highlight) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (itemContext.mounted) {
                                Scrollable.ensureVisible(itemContext, alignment: 0.5, duration: const Duration(milliseconds: 100));
                              }
                            });
                          }

                          return InkWell(
                            onTap: () => onSelected(suggestion),
                            hoverColor: AppTheme.buttonBg,
                            focusColor: Colors.transparent,
                            highlightColor: Colors.transparent,
                            splashColor: Colors.transparent,
                            borderRadius: AppTheme.borderRadius,
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _formatCrypto(suggestion),
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                                  ),
                                  Text(
                                    suggestion.name,
                                    style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void onControllerChange() {
    setState(() {});
  }

  int? extractIdFromText(String text) {
    final match = RegExp(r'\(#(\d+)\)').firstMatch(text);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  String? _validateFromText(String? text) {
    if (text == null || text.isEmpty) {
      return 'Crypto is required';
    }

    int? cid = extractIdFromText(text);
    if (cid == null) {
      return 'Invalid crypto';
    }

    if (_cryptosController.getSymbol(cid) == null) {
      return 'Invalid crypto';
    }

    return null;
  }

  OptionsViewOpenDirection _computeDirection() {
    final renderBox = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) {
      return OptionsViewOpenDirection.down;
    }

    final offset = renderBox.localToGlobal(Offset.zero);
    final mediaQuery = MediaQuery.of(context);
    final usableBottom = mediaQuery.size.height - mediaQuery.viewInsets.bottom;
    final spaceBelow = usableBottom - (offset.dy + renderBox.size.height);
    final spaceAbove = offset.dy - mediaQuery.padding.top;

    return (spaceBelow < 260 && spaceAbove > spaceBelow) ? OptionsViewOpenDirection.up : OptionsViewOpenDirection.down;
  }
}
