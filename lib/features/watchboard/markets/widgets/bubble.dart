import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme.dart';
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
  final CoreDecimal value;
  final String text;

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
    required this.value,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final fontSizeSymbol = (radius * 0.36).clamp(8.0, 50.0);
    final fontSizePercent = (radius * 0.28).clamp(8.0, 16.0);
    final showPercentage = radius > 30.0;

    final symbolStyle = TextStyle(color: AppTheme.text, fontSize: fontSizeSymbol, fontWeight: FontWeight.w600, height: 1);
    final percentStyle = TextStyle(color: AppTheme.text, fontSize: fontSizePercent, fontWeight: FontWeight.w400);

    final extra = calcExtraRadius(value);
    double diameter = (radius * 2) + extra;
    final effectiveRadius = (radius + extra * 0.5).clamp(12.0, 200.0);

    if (tx.symbol.length > 4) {
      final textSize = measureText("#W${tx.symbol}W#", symbolStyle);
      if (diameter < textSize.width) {
        diameter = textSize.width;
      }
    }

    diameter = double.parse(diameter.toStringAsFixed(2));
    final left = double.parse((x - (diameter / 2)).toStringAsFixed(2));
    final top = double.parse((y - (diameter / 2)).toStringAsFixed(2));

    final fi = slotIndex.toDouble();
    final phase = fi * 1.6180339;
    final speed = 0.85 + (fi % 5.0) * 0.12;
    final drift = (effectiveRadius * 0.075).clamp(2.5, 7.0);

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 200),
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
          listenable: Listenable.merge([lavaTime, pointerNotifier, motionNotifier]),
          builder: (context, child) {
            final motions = motionNotifier.value;
            final motion = slotIndex < motions.length ? motions[slotIndex] : 1.0;

            double dx = 0.0;
            double dy = 0.0;

            if (motion > 0.001) {
              final t = lavaTime.value;
              dx = math.sin(t * speed + phase) * drift * motion;
              dy = math.cos(t * speed * 0.78 + phase) * drift * motion;

              final ptr = pointerNotifier.value;
              if (ptr != null) {
                final bx = x + dx;
                final by = y + dy;
                final pdx = bx - ptr.dx;
                final pdy = by - ptr.dy;
                final dist = math.sqrt(pdx * pdx + pdy * pdy);
                const repelRadius = 150.0;
                if (dist < repelRadius && dist > 0.001) {
                  final push = 1.0 - (dist / repelRadius);
                  final strength = push * push * 10.0 * motion;
                  dx += (pdx / dist) * strength;
                  dy += (pdy / dist) * strength;
                }
              }
            }

            return Transform.translate(offset: Offset(dx, dy), child: child);
          },
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                WidgetsTextFlow(
                  end: tx.symbol.toUpperCase(),
                  style: symbolStyle,
                ),
                if (showPercentage)
                  WidgetsNumbersFlow(
                    prefix: value >= CoreDecimal.zero ? '+' : '',
                    end: text,
                    suffix: '%',
                    style: percentStyle,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Size measureText(String text, TextStyle style) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();

    final size = painter.size;
    painter.dispose();
    return size;
  }

  static double calcExtraRadius(CoreDecimal value) {
    const double maxRadius = 10.0;
    if (value == CoreDecimal.zero) return 0.0;

    double absVal = value.toDouble().abs();
    double magnitude = math.pow(10, (math.log(absVal) / math.ln10).floor()).toDouble();
    double normalized = absVal / magnitude;

    if (normalized > 10.0) normalized = 10.0;
    double radius = (normalized / 10.0) * maxRadius;

    return value.toDouble().isNegative ? -radius : radius;
  }
}
