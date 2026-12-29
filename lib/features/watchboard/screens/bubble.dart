import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/content.dart';
import '../../../core/decimal.dart';
import '../../../core/locator.dart';
import '../../../mixins/action_bar.dart';
import '../../../mixins/state.dart';
import '../../../widgets/separator.dart';
import '../markets/controller.dart';
import '../markets/mixins/filterable.dart';
import '../markets/model.dart';
import '../markets/widgets/bubble.dart';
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
  late final Ticker _ticker;

  final List<(MarketsModel, double)> _sortBuffer = <(MarketsModel, double)>[];
  final List<WatchboardsMarketsWidgetsBubbleSlot> slots = <WatchboardsMarketsWidgetsBubbleSlot>[];

  final Float64List _motions = Float64List(40)..fillRange(0, 40, 1.0);

  final ValueNotifier<double> _timeNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<int?> _hoveredNotifier = ValueNotifier<int?>(null);

  List<MarketsModel> txs = const [];
  List<WatchboardsMarketsWidgetsBubbleSlot> bubbles = const [];

  Offset? _targetPointer;
  Offset? _smoothedPointer;

  Size _lastSize = Size.zero;
  int? _hoveredIndex;
  bool _motionsDirty = false;

  Duration _lastElapsed = Duration.zero;

  MarketsController get _controller => CoreLocator.get<MarketsController>();

  @override
  String get marketFilterableKey => "px-group-bubbles";

  @override
  void initState() {
    super.initState();

    _controller.addListener(onMarketChange);
    _processTxs();

    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _timeNotifier.dispose();
    _hoveredNotifier.dispose();
    _controller.removeListener(onMarketChange);
    super.dispose();
  }

  @override
  void marketFilterableOnPriceFiltering(int value) => onMarketChange();

  @override
  void marketFilterableOnPercentFiltering(int value) => onMarketChange();

  @override
  Widget actionbarLeftAction() {
    if (_controller.isEmpty()) {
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

    if (_controller.isEmpty()) {
      return WatchboardsMarketsWidgetsNotice(callback: () => setState(() {}));
    }

    return AppContent(
      padding: const EdgeInsets.all(16),
      spacing: 10,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);

            if (_lastSize != size) {
              _generateSlots(size);
              _lastSize = size;
              _assignBubbles();
            }

            return MouseRegion(
              opaque: false,
              onHover: _updateHover,
              onExit: _onPointerExit,
              child: WatchboardsMarketsWidgetsBubble(
                bubbles: bubbles,
                timeNotifier: _timeNotifier,
                hoveredNotifier: _hoveredNotifier,
                pointerGetter: _getSmoothedPointer,
                motions: _motions,
                getPercentageValue: marketFilterableGetPercentageValue,
                getPercentageText: marketFilterableGetPercentageText,
              ),
            );
          },
        ),
      ],
    );
  }

  void onMarketChange() {
    if (_controller.isBothEqualGroup(txs, _controller.items)) {
      return;
    }

    setState(() {
      _processTxs();
    });
  }

  Offset? _getSmoothedPointer() {
    return _smoothedPointer;
  }

  double _calcExtraRadius(double absVal, bool isNegative) {
    if (absVal == 0.0) return 0.0;

    final magnitude = math.pow(10, (math.log(absVal) / math.ln10).floor()).toDouble();
    final normalized = (absVal / magnitude).clamp(0.0, 10.0);

    return isNegative ? -normalized : normalized;
  }

  double _round2(double v) {
    return (v * 100.0).roundToDouble() * 0.01;
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastElapsed).inMicroseconds * 0.000001).clamp(0.0, 0.05);
    _lastElapsed = elapsed;

    if (dt <= 0) return;

    if (_targetPointer != null) {
      final ptrAlpha = 1.0 - math.exp(-dt * 12.0);
      _smoothedPointer = Offset.lerp(_smoothedPointer ?? _targetPointer, _targetPointer, ptrAlpha);
    } else if (_smoothedPointer != null) {
      _smoothedPointer = null;
    }

    if (_motionsDirty) {
      final hoverInAlpha = 1.0 - math.exp(-dt * 10.0);
      final hoverOutAlpha = 1.0 - math.exp(-dt * 6.0);
      bool stillMoving = false;

      for (int i = 0; i < _motions.length; i++) {
        final goal = _hoveredIndex == i ? 0.0 : 1.0;
        final cur = _motions[i];
        final diff = goal - cur;

        if (diff.abs() > 0.001) {
          final alpha = goal == 0.0 ? hoverInAlpha : hoverOutAlpha;
          _motions[i] = cur + diff * alpha;
          stillMoving = true;
        } else if (cur != goal) {
          _motions[i] = goal;
        }
      }

      _motionsDirty = stillMoving;
    }

    _timeNotifier.value = (_timeNotifier.value + dt) % 300.0;
  }

  void _onPointerExit(PointerExitEvent _) {
    _targetPointer = null;
    if (_hoveredIndex != null) {
      _hoveredIndex = null;
      _hoveredNotifier.value = null;
      _motionsDirty = true;
    }
  }

  void _updateHover(PointerHoverEvent event) {
    final ps = event.localPosition;
    _targetPointer = ps;
    int? hit;

    for (int i = 0; i < bubbles.length; i++) {
      final sx = bubbles[i];
      final dx = ps.dx - sx.x;
      final dy = ps.dy - sx.y;
      final r = sx.diameter * 0.5;

      if ((dx * dx + dy * dy) <= (r * r)) {
        hit = sx.index;
        break;
      }
    }

    if (_hoveredIndex != hit) {
      _hoveredIndex = hit;
      _hoveredNotifier.value = hit;
      _motionsDirty = true;
    }
  }

  void _generateSlots(Size currentSize) {
    if (currentSize == Size.zero) return;

    final List<(double, double, double)> preset;
    final Size baseSize;

    if (currentSize.width < 560) {
      preset = _kPresetSlotsSm;
      baseSize = _kPresetSizeSm;
    } else if (currentSize.width < 800) {
      preset = _kPresetSlotsMd;
      baseSize = _kPresetSizeMd;
    } else if (currentSize.width < 1200) {
      preset = _kPresetSlotsLg;
      baseSize = _kPresetSizeLg;
    } else {
      preset = _kPresetSlotsXl;
      baseSize = _kPresetSizeXl;
    }

    final maxBaseR = preset[0].$3;
    final maxAllowedR = math.min(currentSize.width, currentSize.height) * 0.5;
    final radiusScale = maxBaseR > maxAllowedR ? (maxAllowedR / maxBaseR) : 1.0;

    final offsetX = (currentSize.width - baseSize.width) * 0.5;
    final offsetY = (currentSize.height - baseSize.height) * 0.5;

    slots.clear();

    for (int i = 0; i < preset.length; i++) {
      final (bx, by, br) = preset[i];
      final r = _round2(br * radiusScale);
      final maxX = math.max(r, currentSize.width - r);
      final maxY = math.max(r, currentSize.height - r);

      slots.add(
        WatchboardsMarketsWidgetsBubbleSlot(
          index: i,
          x: _round2((bx + offsetX).clamp(r, maxX)),
          y: _round2((by + offsetY).clamp(r, maxY)),
          radius: r,
          phase: i * 1.618033988749895,
          speed: 0.85 + (i % 5) * 0.12,
        ),
      );
    }
  }

  void _assignBubbles() {
    if (txs.isEmpty || slots.isEmpty) return;

    _sortBuffer.clear();
    for (int i = 0; i < txs.length; i++) {
      final tx = txs[i];
      _sortBuffer.add((tx, marketFilterableGetPercentageValue(tx).toDouble().abs()));
    }
    _sortBuffer.sort((a, b) => b.$2.compareTo(a.$2));

    final activeCount = math.min(_sortBuffer.length, slots.length);
    final nextBubbles = <WatchboardsMarketsWidgetsBubbleSlot>[];

    for (int i = 0; i < activeCount; i++) {
      final slot = slots[i];
      final (nextTx, absVal) = _sortBuffer[i];
      final val = marketFilterableGetPercentageValue(nextTx);
      final nextPositive = val >= CoreDecimal.zero;

      if (slot.lastPositive != null && slot.lastPositive != nextPositive) {
        slot.flipTime = _timeNotifier.value;
      }

      final extra = _calcExtraRadius(absVal, !nextPositive);
      final nextRadius = (slot.radius + extra * 0.5).clamp(12.0, 200.0);

      slot.lastPositive = nextPositive;
      slot.tx = nextTx;
      slot.sign = nextPositive ? 1.0 : -1.0;
      slot.safeFlip = (slot.flipTime + 11.0).clamp(1.0, 349.0);
      slot.effectiveRadius = nextRadius;
      slot.diameter = _round2(nextRadius * 2);
      slot.drift = (nextRadius * 0.075).clamp(2.5, 7.0);

      nextBubbles.add(slot);
    }

    bubbles = nextBubbles;
  }

  void _processTxs() {
    final nonStable = <MarketsModel>[];
    for (final m in _controller.items) {
      if (!m.isStableCoin) nonStable.add(m);
    }
    txs = marketFilterableFilter(nonStable);
    _assignBubbles();
  }
}

const Size _kPresetSizeXl = Size(1725.0, 730.0);
const List<(double, double, double)> _kPresetSlotsXl = [
  (1126.71, 325.22, 150.0),
  (616.02, 258.49, 135.0),
  (915.08, 498.36, 120.0),
  (868.34, 270.03, 109.5),
  (691.46, 483.84, 99.0),
  (1164.79, 571.53, 94.5),
  (772.14, 88.56, 90.0),
  (591.33, 645.88, 85.5),
  (1330.42, 201.84, 81.0),
  (400.59, 293.14, 76.5),
  (1021.57, 662.1, 69.0),
  (1041.65, 98.1, 66.75),
  (495.53, 523.25, 64.5),
  (1294.73, 464.09, 62.25),
  (565.52, 64.17, 60.0),
  (785.38, 628.53, 57.75),
  (1185.29, 122.59, 55.5),
  (483.43, 399.96, 53.25),
  (1276.35, 674.14, 51.0),
  (916.08, 78.44, 48.75),
  (458.02, 681.24, 46.5),
  (1326.11, 342.77, 44.25),
  (471.28, 146.52, 42.0),
  (907.29, 663.84, 39.75),
  (1133.85, 37.64, 37.5),
  (410.61, 460.18, 35.25),
  (1298.1, 565.22, 33.0),
  (657.52, 34.94, 30.75),
  (713.2, 685.97, 28.5),
  (1275.67, 102.7, 26.25),
  (338.78, 206.41, 24.0),
  (1117.48, 686.65, 24.0),
  (975.86, 27.18, 24.0),
  (391.39, 643.65, 24.0),
  (1365.93, 405.45, 24.0),
  (483.66, 26.76, 24.0),
  (844.2, 693.57, 24.0),
  (1210.42, 40.87, 24.0),
  (341.44, 413.29, 24.0),
  (1353.88, 697.57, 24.0),
];

const Size _kPresetSizeLg = Size(914.0, 730.0);
const List<(double, double, double)> _kPresetSlotsLg = [
  (520.03, 372.02, 110.0),
  (328.0, 280.97, 99.0),
  (468.38, 566.9, 88.0),
  (564.08, 182.54, 80.3),
  (348.74, 453.66, 72.6),
  (628.76, 520.63, 69.3),
  (419.83, 138.66, 66.0),
  (314.85, 589.57, 62.7),
  (669.27, 281.7, 59.4),
  (169.46, 303.87, 56.1),
  (591.87, 640.09, 50.6),
  (579.63, 48.94, 48.95),
  (228.76, 488.04, 47.3),
  (676.0, 410.55, 45.65),
  (304.91, 134.62, 44.0),
  (395.19, 680.94, 42.35),
  (690.14, 178.73, 40.7),
  (193.95, 400.7, 39.05),
  (693.44, 611.63, 37.4),
  (446.15, 35.24, 35.75),
  (216.86, 617.14, 34.1),
  (745.36, 341.62, 32.45),
  (220.3, 199.9, 30.8),
  (516.88, 679.01, 29.15),
  (642.1, 101.08, 27.5),
  (156.03, 459.42, 25.85),
  (733.91, 492.94, 24.2),
  (339.5, 71.99, 22.55),
  (327.06, 677.29, 20.9),
  (744.9, 215.04, 20.0),
  (97.69, 266.12, 20.0),
  (662.86, 666.03, 20.0),
  (506.89, 36.54, 20.0),
  (176.93, 573.57, 20.0),
  (809.14, 394.17, 20.0),
  (213.24, 101.5, 20.0),
  (462.51, 683.19, 20.0),
  (705.57, 90.99, 20.0),
  (83.25, 399.64, 20.0),
  (760.23, 595.14, 20.0),
];

const Size _kPresetSizeMd = Size(720.0, 730.0);
const List<(double, double, double)> _kPresetSlotsMd = [
  (419.09, 368.39, 90.0),
  (270.62, 279.24, 81.0),
  (365.53, 523.46, 72.0),
  (440.98, 211.66, 65.7),
  (276.99, 422.05, 59.4),
  (502.05, 493.95, 56.7),
  (331.39, 154.96, 54.0),
  (239.46, 530.76, 51.3),
  (539.75, 292.83, 48.6),
  (143.74, 311.01, 45.9),
  (463.27, 588.6, 41.4),
  (427.15, 102.81, 40.05),
  (181.4, 457.56, 38.7),
  (544.95, 405.99, 37.35),
  (223.15, 167.76, 36.0),
  (315.2, 622.27, 34.65),
  (544.09, 206.95, 33.3),
  (144.73, 392.3, 31.95),
  (557.47, 566.46, 30.6),
  (360.06, 72.66, 29.25),
  (167.74, 572.92, 27.9),
  (594.03, 350.43, 26.55),
  (169.85, 234.65, 25.2),
  (400.41, 617.02, 23.85),
  (493.84, 136.11, 22.5),
  (119.13, 443.35, 21.15),
  (581.36, 467.27, 20.0),
  (261.08, 121.27, 20.0),
  (258.63, 606.8, 20.0),
  (591.78, 242.2, 20.0),
  (77.18, 289.66, 20.0),
  (524.92, 610.29, 20.0),
  (404.26, 42.95, 20.0),
  (135.43, 532.3, 20.0),
  (642.4, 388.4, 20.0),
];

const Size _kPresetSizeSm = Size(558.0, 730.0);
const List<(double, double, double)> _kPresetSlotsSm = [
  (325.88, 364.29, 65.0),
  (217.06, 300.1, 58.5),
  (287.67, 477.89, 52.0),
  (317.59, 249.2, 47.45),
  (222.36, 404.29, 42.9),
  (381.82, 459.12, 40.95),
  (240.96, 201.36, 39.0),
  (195.41, 484.0, 37.05),
  (414.05, 308.62, 35.1),
  (124.04, 323.64, 33.15),
  (356.74, 529.49, 29.9),
  (336.22, 170.89, 28.93),
  (152.24, 430.61, 27.95),
  (416.22, 396.54, 26.98),
  (175.29, 221.79, 26.0),
  (235.95, 540.53, 25.03),
  (393.16, 249.53, 24.05),
  (124.05, 383.36, 23.08),
  (417.66, 515.79, 22.1),
  (284.71, 154.54, 21.13),
  (139.0, 507.73, 20.15),
  (446.73, 356.74, 19.18),
  (141.71, 271.19, 18.2),
  (308.08, 548.21, 17.23),
  (372.91, 210.13, 16.25),
];
