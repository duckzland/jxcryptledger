import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/decimal.dart';
import '../../../../widgets/numbers/flow.dart';
import '../../../../widgets/text/flow.dart';
import '../model.dart';

class WatchboardsMarketsWidgetsBubble extends StatelessWidget {
  final int slotIndex;
  final ValueNotifier<double> lavaTime;
  final ValueNotifier<Offset?> pointerNotifier;
  final ValueNotifier<List<double>> motionNotifier;
  final ValueChanged<int?> onHoverChanged;
  final MarketsModel tx;
  final double x;
  final double y;
  final double radius;
  final bool showPercentage;
  final TextStyle symbolStyle;
  final TextStyle percentStyle;
  final double phase;
  final double speed;
  final CoreDecimal value;
  final String text;

  static const _animDuration = Duration(milliseconds: 200);
  static const _repelRadius = 150.0;
  static const _repelRadiusSq = _repelRadius * _repelRadius;
  static const _maxExtraRadius = 10.0;

  static final TextPainter _sharedPainter = TextPainter(textDirection: TextDirection.ltr, maxLines: 1);
  static final Map<int, double> _widthCache = <int, double>{};

  const WatchboardsMarketsWidgetsBubble({
    super.key,
    required this.slotIndex,
    required this.lavaTime,
    required this.pointerNotifier,
    required this.motionNotifier,
    required this.onHoverChanged,
    required this.tx,
    required this.x,
    required this.y,
    required this.radius,
    required this.showPercentage,
    required this.symbolStyle,
    required this.percentStyle,
    required this.phase,
    required this.speed,
    required this.value,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final extra = calcExtraRadius(value);
    double diameter = (radius * 2) + extra;
    final effectiveRadius = (radius + extra * 0.5).clamp(12.0, 200.0);

    final upperSymbol = tx.symbol.toUpperCase();
    if (upperSymbol.length > 4) {
      final minWidth = _measureTextWidth(upperSymbol, symbolStyle);
      if (diameter < minWidth) {
        diameter = minWidth;
      }
    }

    diameter = _round2(diameter);
    final left = _round2(x - (diameter * 0.5));
    final top = _round2(y - (diameter * 0.5));
    final drift = (effectiveRadius * 0.075).clamp(2.5, 7.0);

    return AnimatedPositioned(
      duration: _animDuration,
      curve: Curves.linear,
      left: left,
      top: top,
      width: diameter,
      height: diameter,
      child: MouseRegion(
        opaque: false,
        onEnter: (_) => onHoverChanged(slotIndex),
        onExit: (_) => onHoverChanged(null),
        child: ListenableBuilder(
          listenable: lavaTime,
          builder: (context, child) {
            final motions = motionNotifier.value;
            final motion = slotIndex < motions.length ? motions[slotIndex] : 1.0;

            if (motion <= 0.001) return child!;

            final t = lavaTime.value;
            double dx = math.sin(t * speed + phase) * drift * motion;
            double dy = math.cos(t * speed * 0.78 + phase) * drift * motion;

            final ptr = pointerNotifier.value;
            if (ptr != null) {
              final bx = x + dx;
              final by = y + dy;
              final pdx = bx - ptr.dx;
              final pdy = by - ptr.dy;
              final distSq = pdx * pdx + pdy * pdy;
              if (distSq < _repelRadiusSq && distSq > 0.0001) {
                final dist = math.sqrt(distSq);
                final push = 1.0 - (dist / _repelRadius);
                final strength = push * push * 10.0 * motion;
                dx += (pdx / dist) * strength;
                dy += (pdy / dist) * strength;
              }
            }

            return Transform.translate(offset: Offset(dx, dy), child: child);
          },
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                WidgetsTextFlow(end: upperSymbol, style: symbolStyle),
                if (showPercentage)
                  WidgetsNumbersFlow(prefix: value >= CoreDecimal.zero ? '+' : '', end: text, suffix: '%', style: percentStyle),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static double _round2(double v) => (v * 100.0).roundToDouble() * 0.01;

  static double _measureTextWidth(String symbol, TextStyle style) {
    final key = Object.hash(symbol, style.fontSize);
    final cached = _widthCache[key];
    if (cached != null) return cached;

    if (_widthCache.length > 256) _widthCache.clear();
    _sharedPainter.text = TextSpan(text: '#W${symbol}W#', style: style);
    _sharedPainter.layout();
    final width = _sharedPainter.width;
    _widthCache[key] = width;
    return width;
  }

  static double calcExtraRadius(CoreDecimal value) {
    if (value == CoreDecimal.zero) return 0.0;

    final absVal = value.toDouble().abs();
    final magnitude = math.pow(10, (math.log(absVal) / math.ln10).floor()).toDouble();
    final normalized = (absVal / magnitude).clamp(0.0, 10.0);
    final radius = (normalized / 10.0) * _maxExtraRadius;

    return value.toDouble().isNegative ? -radius : radius;
  }
}
