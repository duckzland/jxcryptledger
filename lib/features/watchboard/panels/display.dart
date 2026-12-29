import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/decimal.dart';
import '../../../core/locator.dart';
import '../../../widgets/numbers/flow.dart';
import '../../../widgets/backgrounds/pixelated.dart';
import '../../../widgets/text/selectable.dart';
import '../../cryptos/controller.dart';
import '../../watchers/controller.dart';
import 'controller.dart';
import 'model.dart';
import 'buttons.dart';

class PanelsDisplay extends StatefulWidget {
  final PanelsModel tix;
  final bool isDragging;

  const PanelsDisplay({super.key, required this.tix, required this.isDragging});

  @override
  State<PanelsDisplay> createState() => _PanelsDisplayState();
}

class _PanelsDisplayState extends State<PanelsDisplay> {
  PanelsController get _controller => CoreLocator.get<PanelsController>();
  CryptosController get _cryptosController => CoreLocator.get<CryptosController>();
  WatchersController get _wxController => CoreLocator.get<WatchersController>();

  static final List<StateSetter> _subscribers = [];

  static dynamic _activePanelId;

  CoreDecimal? _rate;

  @override
  void initState() {
    super.initState();
    _subscribers.add(setState);
  }

  @override
  void didUpdateWidget(covariant PanelsDisplay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_controller.isBothEqual(oldWidget.tix, widget.tix)) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _subscribers.remove(setState);
    super.dispose();
  }

  void _handleToggle() {
    final myId = widget.tix.tid;
    _activePanelId = (_activePanelId == myId) ? null : myId;

    for (final setter in _subscribers) {
      setter(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isThisOneActive = _activePanelId == widget.tix.tid;

    final targetColor = _resolveBackground();

    final content = WidgetsBackgroundsPixelated(
      color: targetColor,
      borderColor: AppTheme.background,
      child: SizedBox(
        width: double.infinity,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: _buildText()),
      ),
    );

    return MouseRegion(
      cursor: widget.isDragging ? SystemMouseCursors.move : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: _handleToggle,
        child: SizedBox(
          width: double.infinity,
          child: Stack(
            children: [
              content,
              ListenableBuilder(
                listenable: _wxController,
                builder: (context, _) {
                  final linked = _wxController.getLinked("panels-${widget.tix.tid}");

                  return Stack(
                    children: [
                      if (linked != null)
                        Positioned(
                          top: 8,
                          left: 6,
                          child: Icon(
                            Icons.add_alarm,
                            size: 16,
                            color: linked.isSpent ? AppTheme.textMuted.withAlpha(105) : AppTheme.text.withAlpha(205),
                          ),
                        ),

                      if (widget.tix.isLinked)
                        Positioned(
                          top: 8,
                          left: linked != null ? 24 : 6,
                          child: Icon(Icons.account_balance_wallet, size: 16, color: AppTheme.text.withAlpha(205)),
                        ),

                      if (isThisOneActive && !widget.isDragging)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: PanelsButtons(tix: widget.tix, tixController: _controller, linkedWatcher: linked, onAction: () {}),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildText() {
    final tix = widget.tix;

    String sourceSymbol = _cryptosController.getSymbol(tix.srId) ?? "";
    String targetSymbol = _cryptosController.getSymbol(tix.rrId) ?? "";

    final pv = (tix.oldRate * tix.srAmount).toStringFormatted(maxDecimals: tix.digit, smartDecimal: true, limitDecimals: 15);
    final tv = (tix.rate * tix.srAmount).toStringFormatted(maxDecimals: tix.digit, smartDecimal: true, limitDecimals: 15);

    final tr = tix.rate.toStringFormatted(maxDecimals: tix.digit);
    final rtr = (tix.rate.sign == 0 ? CoreDecimal.zero : (CoreDecimal.one / tix.rate)).toStringFormatted(maxDecimals: tix.digit);

    final fromText = "${tix.srAmount.toStringFormatted()} $sourceSymbol to $targetSymbol";
    final toText = "$tv $targetSymbol";

    final rate = _rate;
    _rate = tix.oldRate;

    final text = tix.rate > CoreDecimal.zero
        ? [
            WidgetsTextSelectable(
              fromText,
              style: fromText.length > 30
                  ? const TextStyle(height: 1.2, fontWeight: FontWeight.w600, fontSize: 12)
                  : const TextStyle(height: 1.2, fontWeight: FontWeight.w600, fontSize: 13),
              selectable: !widget.isDragging,
            ),
            WidgetsNumbersFlow(
              begin: rate != null ? pv : null,
              end: tv,
              suffix: " $targetSymbol",
              style: toText.length > 30
                  ? const TextStyle(height: 1.3, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()], fontSize: 22)
                  : const TextStyle(height: 1.3, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()], fontSize: 25),
              selectable: !widget.isDragging,
            ),
            WidgetsTextSelectable(
              "1 $sourceSymbol = $tr $targetSymbol",
              style: const TextStyle(height: 1.3, fontSize: 12, fontWeight: FontWeight.w400),
              selectable: !widget.isDragging,
            ),
            WidgetsTextSelectable(
              "1 $targetSymbol = $rtr $sourceSymbol",
              style: const TextStyle(height: 1.3, fontSize: 12, fontWeight: FontWeight.w400),
              selectable: !widget.isDragging,
            ),
          ]
        : [
            Text(
              tix.rate == CoreDecimal.fromInt(-9999) ? "Fetching new rate..." : "Loading...",
              style: const TextStyle(height: 1.2, fontSize: 13, fontWeight: FontWeight.w400),
            ),
          ];

    return text;
  }

  Color _resolveBackground() {
    final status = widget.tix.status;
    switch (status) {
      case 1:
        return AppTheme.green;
      case -1:
        return AppTheme.red;
      default:
        return AppTheme.panelBg;
    }
  }
}
