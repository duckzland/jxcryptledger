import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/content.dart';
import '../../../app/theme.dart';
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
    with MixinsState, MixinsActionBar<WatchboardScreensBubble>, WatchboardMarketsMixinsFilterable<WatchboardScreensBubble> {
  final List<MarketsModel> _sortBuffer = <MarketsModel>[];
  final List<WatchboardsMarketsWidgetsBubbleSlot> slots = <WatchboardsMarketsWidgetsBubbleSlot>[];
  final List<double> _motions = List<double>.filled(40, 1.0);

  final ValueNotifier<double> _timeNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<int?> _hoveredNotifier = ValueNotifier<int?>(null);

  List<MarketsModel> txs = const [];
  List<WatchboardsMarketsWidgetsBubbleSlot> bubbles = const [];

  Offset? _targetPointer;
  Offset? _smoothedPointer;

  Size _lastSize = Size.zero;
  Size _currentSize = Size.zero;

  int? _hoveredIndex;
  Timer? _timer;

  MarketsController get _controller => CoreLocator.get<MarketsController>();

  @override
  String get marketFilterableKey => "px-group-bubbles";

  @override
  void initState() {
    super.initState();

    _controller.addListener(onMarketChange);
    _processTxs();

    _timer = Timer.periodic(const Duration(milliseconds: 90), (_) {
      if (!mounted || !TickerMode.valuesOf(context).enabled) return;

      _smoothedPointer = _targetPointer == null ? null : Offset.lerp(_smoothedPointer ?? _targetPointer, _targetPointer, 0.35);

      for (int i = 0; i < _motions.length; i++) {
        final goal = _hoveredIndex == i ? 0.0 : 1.0;
        final cur = _motions[i];
        final diff = goal - cur;

        _motions[i] = diff.abs() > 0.005 ? cur + diff * (goal == 0.0 ? 0.28 : 0.18) : goal;
      }

      _timeNotifier.value += 0.09;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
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
    List<Widget> navigation = [widget.screenNavigation];
    if (_controller.isNotEmpty()) {
      navigation = [widget.screenNavigation, const WidgetsSeparator(), marketFilterableRankFilters(), marketFilterablePercentFilters()];
    }

    return Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: navigation);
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
            _currentSize = Size(constraints.maxWidth, constraints.maxHeight);

            if (_lastSize != _currentSize) {
              _generateSlots(_currentSize);
              _lastSize = _currentSize;
              _assignBubbles();
            }

            return MouseRegion(
              opaque: false,
              onHover: _updateHover,
              onExit: (_) {
                _targetPointer = null;
                if (_hoveredIndex != null) {
                  _hoveredIndex = null;
                  _hoveredNotifier.value = null;
                }
              },
              child: WatchboardsMarketsWidgetsBubble(
                bubbles: bubbles,
                timeNotifier: _timeNotifier,
                hoveredNotifier: _hoveredNotifier,
                pointerGetter: () => _smoothedPointer,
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

  double _round2(double v) {
    return (v * 100.0).roundToDouble() * 0.01;
  }

  void _updateHover(PointerHoverEvent event) {
    final ps = event.localPosition;

    _targetPointer = ps;
    int? hit;

    for (int i = 0; i < bubbles.length; i++) {
      final sx = bubbles[i];

      if (!sx.showPercentage) break;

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
    }
  }

  void _generateSlots(Size currentSize) {
    if (txs.isEmpty || currentSize == Size.zero) return;

    double maxRadius = 150.0;
    double minRadius = 24.0;
    double margin = 6.0;
    int maxSlot = 40;

    if (currentSize.width < 1200) {
      maxRadius = 110.0;
      minRadius = 20.0;
      margin = 5.0;
      maxSlot = 40;
    }

    if (currentSize.width < 800) {
      maxRadius = 90.0;
      minRadius = 20.0;
      margin = 4.0;
      maxSlot = 35;
    }

    if (currentSize.width < 560) {
      maxRadius = 65.0;
      minRadius = 16.0;
      margin = 4.0;
      maxSlot = 25;
    }

    if (maxRadius > currentSize.width) maxRadius = currentSize.width / 2;
    if (maxRadius > currentSize.height) maxRadius = currentSize.height / 2;

    double angle = 0.0;
    const double ratio = (1 + 2.23606797749979) / 2;

    slots.clear();

    for (int i = 0; i < maxSlot; i++) {
      double radius = minRadius;

      if (i == 0) {
        radius = maxRadius;
      } else if (i == 1) {
        radius = maxRadius * 0.90;
      } else if (i == 2) {
        radius = maxRadius * 0.80;
      } else if (i == 3) {
        radius = maxRadius * 0.73;
      } else if (i >= 4 && i <= 9) {
        radius = maxRadius * (0.66 - ((i - 4) * 0.03));
      } else if (i >= 10 && i <= 34) {
        radius = maxRadius * (0.46 - ((i - 10) * 0.015));
      }

      radius = radius.clamp(minRadius, maxRadius);

      final rDist = math.sqrt(i) * (maxRadius * 0.6);
      final startX = (currentSize.width / 2) + math.cos(angle) * rDist;
      final startY = (currentSize.height / 2) + math.sin(angle) * rDist;

      angle += ratio * 2 * math.pi;

      slots.add(
        WatchboardsMarketsWidgetsBubbleSlot(
          index: i,
          radius: radius,
          x: startX.clamp(radius, (currentSize.width - radius).clamp(radius, currentSize.width)),
          y: startY.clamp(radius, (currentSize.height - radius).clamp(radius, currentSize.height)),
          phase: i * 1.618033988749895,
          speed: 0.85 + (i % 5) * 0.12,
        ),
      );
    }

    const double gravityForce = 0.35;
    const int relaxationIterations = 90;
    final centerX = currentSize.width / 2;
    final centerY = currentSize.height / 2;

    for (int pass = 0; pass < relaxationIterations; pass++) {
      for (final b in slots) {
        final dx = centerX - b.x;
        final dy = centerY - b.y;
        final dist = math.sqrt(dx * dx + dy * dy);

        if (dist > 1.0) {
          b.x += (dx / dist) * gravityForce;
          b.y += (dy / dist) * gravityForce;
        }

        if (b.x - b.radius < 0) b.x = b.radius;
        if (b.x + b.radius > currentSize.width) b.x = currentSize.width - b.radius;
        if (b.y - b.radius < 0) b.y = b.radius;
        if (b.y + b.radius > currentSize.height) b.y = currentSize.height - b.radius;
      }

      for (int i = 0; i < slots.length; i++) {
        for (int j = i + 1; j < slots.length; j++) {
          final b1 = slots[i];
          final b2 = slots[j];

          final dx = b2.x - b1.x;
          final dy = b2.y - b1.y;
          final distance = math.sqrt(dx * dx + dy * dy);
          final minDist = b1.radius + b2.radius + margin;

          if (distance < minDist) {
            final overlap = minDist - distance;
            final nx = distance == 0 ? 1.0 : dx / distance;
            final ny = distance == 0 ? 0.0 : dy / distance;

            b1.x -= nx * overlap * 0.5;
            b1.y -= ny * overlap * 0.5;
            b2.x += nx * overlap * 0.5;
            b2.y += ny * overlap * 0.5;
          }
        }
      }
    }

    for (final slot in slots) {
      final r = _round2(slot.radius);
      final fontSizeSymbol = (r * 0.36).clamp(8.0, 50.0);
      final fontSizePercent = (r * 0.28).clamp(8.0, 16.0);

      slot.radius = r;
      slot.x = _round2(slot.x);
      slot.y = _round2(slot.y);
      slot.showPercentage = r > 30.0;
      slot.symbolStyle = TextStyle(color: AppTheme.text, fontSize: fontSizeSymbol, fontWeight: FontWeight.w600, height: 1);
      slot.percentStyle = TextStyle(color: AppTheme.text, fontSize: fontSizePercent, fontWeight: FontWeight.w400);
      slot.effectiveRadius = r;
      slot.diameter = r * 2;
      slot.drift = (r * 0.075).clamp(2.5, 7.0);
    }
  }

  void _assignBubbles() {
    if (txs.isEmpty || slots.isEmpty) return;

    _sortBuffer
      ..clear()
      ..addAll(txs)
      ..sort((a, b) => marketFilterableGetPercentageValue(b).abs().compareTo(marketFilterableGetPercentageValue(a).abs()));

    final activeCount = math.min(_sortBuffer.length, slots.length);
    final nextBubbles = <WatchboardsMarketsWidgetsBubbleSlot>[];

    for (int i = 0; i < activeCount; i++) {
      final slot = slots[i];
      final nextTx = _sortBuffer[i];
      final val = marketFilterableGetPercentageValue(nextTx);
      final nextPositive = val >= CoreDecimal.zero;

      if (slot.lastPositive != null && slot.lastPositive != nextPositive) {
        slot.flipTime = _timeNotifier.value;
      }

      final extra = _calcExtraRadius(val);
      final nextRadius = (slot.radius + extra * 0.5).clamp(12.0, 200.0);

      slot.lastPositive = nextPositive;
      slot.tx = nextTx;
      slot.sign = nextPositive ? 1.0 : -1.0;
      slot.safeFlip = (slot.flipTime + 11.0).clamp(1.0, 1499.0);
      slot.effectiveRadius = nextRadius;
      slot.diameter = _round2(nextRadius * 2);
      slot.drift = (nextRadius * 0.075).clamp(2.5, 7.0);

      nextBubbles.add(slot);
    }

    bubbles = nextBubbles;
  }

  void onMarketChange() {
    if (_controller.isBothEqualGroup(txs, _controller.items)) {
      return;
    }

    setState(() {
      _processTxs();
    });
  }

  void _processTxs() {
    final nonStable = _controller.items.where((m) => !m.isStableCoin).toList();
    txs = marketFilterableFilter(nonStable);
    _assignBubbles();
  }

  double _calcExtraRadius(CoreDecimal value) {
    if (value == CoreDecimal.zero) return 0.0;

    final absVal = value.toDouble().abs();
    final magnitude = math.pow(10, (math.log(absVal) / math.ln10).floor()).toDouble();
    final normalized = (absVal / magnitude).clamp(0.0, 10.0);
    final radius = (normalized / 10.0) * 10.0;

    return value.toDouble().isNegative ? -radius : radius;
  }
}
