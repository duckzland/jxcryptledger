import 'package:material_ui/material_ui.dart';

import '../../../app/content.dart';
import '../../../core/decimal.dart';
import '../../../core/locator.dart';
import '../../../mixins/action_bar.dart';
import '../../../mixins/state.dart';
import '../../../widgets/separator.dart';
import '../bubbles/controller.dart';
import '../bubbles/display.dart';
import '../markets/controller.dart';
import '../markets/mixins/filterable.dart';
import '../markets/model.dart';
import '../markets/widgets/notice.dart';

class WatchboardScreensBubble extends StatefulWidget {
  final Widget screenNavigation;
  const WatchboardScreensBubble({super.key, required this.screenNavigation});

  @override
  State<WatchboardScreensBubble> createState() => _WatchboardScreensBubbleState();
}

class _WatchboardScreensBubbleState extends State<WatchboardScreensBubble>
    with
        SingleTickerProviderStateMixin,
        MixinsState,
        MixinsActionBar<WatchboardScreensBubble>,
        WatchboardMarketsMixinsFilterable<WatchboardScreensBubble> {
  late final BubblesController _bubbleController;

  List<MarketsModel> _txs = const [];

  MarketsController get _marketsController => CoreLocator.get<MarketsController>();

  @override
  String get marketFilterableKey => "px-group-bubbles";

  @override
  void initState() {
    super.initState();
    _bubbleController = BubblesController(this);
    _marketsController.addListener(onMarketChange);
    _processTxs();
  }

  @override
  void dispose() {
    _bubbleController.dispose();
    _marketsController.removeListener(onMarketChange);
    super.dispose();
  }

  @override
  void marketFilterableOnPriceFiltering(int value) => onMarketChange();

  @override
  void marketFilterableOnPercentFiltering(int value) => onMarketChange();

  @override
  Widget actionbarLeftAction() {
    if (_marketsController.isEmpty()) {
      return Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: [widget.screenNavigation]);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [widget.screenNavigation, const WidgetsSeparator(), marketFilterableRankFilters(), marketFilterablePercentFilters()],
    );
  }

  @override
  Widget build(BuildContext context) {
    actionbarRegister("Crypto Bubbles");

    if (_marketsController.isEmpty()) {
      return WatchboardsMarketsWidgetsNotice(callback: () => setState(() {}));
    }

    return AppContent(
      padding: const EdgeInsets.all(16),
      spacing: 10,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            _bubbleController.updateLayout(Size(constraints.maxWidth, constraints.maxHeight));

            return MouseRegion(
              opaque: false,
              onHover: (event) => _bubbleController.updatePointer(event.localPosition),
              onExit: (_) => _bubbleController.clearPointer(),
              child: BubblesDisplay(
                bubbles: _bubbleController.bubbles,
                timeNotifier: _bubbleController.timeNotifier,
                hoveredNotifier: _bubbleController.hoveredNotifier,
                pointerGetter: () => _bubbleController.smoothedPointer,
                motions: _bubbleController.motions,
              ),
            );
          },
        ),
      ],
    );
  }

  void onMarketChange() {
    if (_marketsController.isBothEqualGroup(_txs, _marketsController.items)) {
      return;
    }

    setState(() {
      _processTxs();
    });
  }

  void _processTxs() {
    final nonStable = <MarketsModel>[];
    for (final m in _marketsController.items) {
      if (!m.isStableCoin) nonStable.add(m);
    }

    _txs = marketFilterableFilter(nonStable);

    final inputs = <BubbleInput>[];
    for (final tx in _txs) {
      final val = marketFilterableGetPercentageValue(tx);
      inputs.add((
        symbol: tx.symbol,
        rate: marketFilterableGetPercentageText(tx),
        absValue: val.toDouble().abs(),
        isPositive: val >= CoreDecimal.zero,
      ));
    }

    _bubbleController.updateInputs(inputs);
  }
}
