import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../app/shaders.dart';
import '../../../../app/theme.dart';
import '../../../../core/decimal.dart';
import '../../../../widgets/numbers/flow.dart';
import '../../../../widgets/text/flow.dart';
import '../model.dart';

class WatchboardsMarketsWidgetsBubbleSlot {
  final int index;
  final double phase;
  final double speed;

  double x;
  double y;
  double radius;
  double effectiveRadius;
  double diameter;
  double drift;
  double sign;
  double flipTime;
  double safeFlip;

  bool showPercentage;
  bool? lastPositive;

  TextStyle symbolStyle;
  TextStyle percentStyle;

  MarketsModel? tx;

  WatchboardsMarketsWidgetsBubbleSlot({
    required this.index,
    required this.x,
    required this.y,
    required this.radius,
    required this.phase,
    required this.speed,
  }) : effectiveRadius = radius,
       diameter = radius * 2,
       drift = (radius * 0.075).clamp(2.5, 7.0),
       showPercentage = radius > 30.0,
       symbolStyle = TextStyle(color: AppTheme.text, fontSize: (radius * 0.36).clamp(8.0, 50.0), fontWeight: FontWeight.w600, height: 1),
       percentStyle = TextStyle(color: AppTheme.text, fontSize: (radius * 0.28).clamp(8.0, 16.0), fontWeight: FontWeight.w400),
       sign = 1.0,
       flipTime = -10.0,
       safeFlip = 1.0;
}

class WatchboardsMarketsWidgetsBubble extends StatefulWidget {
  final List<WatchboardsMarketsWidgetsBubbleSlot> bubbles;
  final ValueNotifier<double> timeNotifier;
  final ValueNotifier<int?> hoveredNotifier;
  final ValueGetter<Offset?> pointerGetter;
  final List<double> motions;
  final CoreDecimal Function(MarketsModel tx) getPercentageValue;
  final String Function(MarketsModel tx) getPercentageText;

  const WatchboardsMarketsWidgetsBubble({
    super.key,
    required this.bubbles,
    required this.timeNotifier,
    required this.hoveredNotifier,
    required this.pointerGetter,
    required this.motions,
    required this.getPercentageValue,
    required this.getPercentageText,
  });

  @override
  State<WatchboardsMarketsWidgetsBubble> createState() => _WatchboardsMarketsWidgetsBubbleState();
}

class _WatchboardsMarketsWidgetsBubbleState extends State<WatchboardsMarketsWidgetsBubble> {
  ui.FragmentShader? _shader;
  List<WatchboardsMarketsWidgetsBubbleSlot> _sortedBubbles = const [];

  @override
  void initState() {
    super.initState();
    _sortBubbles();

    final prog = AppShaders.get(
      'shaders/bubble.frag',
      onLoaded: (p) {
        if (mounted && _shader == null) {
          final s = p.fragmentShader();
          _uploadStaticColors(s);
          setState(() => _shader = s);
        }
      },
    );

    if (prog != null) {
      final s = prog.fragmentShader();
      _uploadStaticColors(s);
      _shader = s;
    }
  }

  @override
  void didUpdateWidget(covariant WatchboardsMarketsWidgetsBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bubbles != widget.bubbles) {
      _sortBubbles();
    }
  }

  @override
  void dispose() {
    _shader?.dispose();
    _shader = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (shader != null)
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _WatchboardsMarketsWidgetsBubblePainter(
                  shader: shader,
                  bubbles: _sortedBubbles,
                  timeNotifier: widget.timeNotifier,
                  pointerGetter: widget.pointerGetter,
                  motions: widget.motions,
                ),
              ),
            ),
          ),
        ValueListenableBuilder<int?>(
          valueListenable: widget.hoveredNotifier,
          builder: (context, hoveredIdx, _) {
            return Flow(
              delegate: _WatchboardsMarketsWidgetsBubbleLabelsFlowDelegate(
                bubbles: widget.bubbles,
                timeNotifier: widget.timeNotifier,
                pointerGetter: widget.pointerGetter,
                motions: widget.motions,
              ),
              children: widget.bubbles.map((slot) {
                final tx = slot.tx!;
                final upperSymbol = tx.symbol.toUpperCase();
                final canSelect = slot.showPercentage && hoveredIdx == slot.index;
                final value = widget.getPercentageValue(tx);
                final text = widget.getPercentageText(tx);

                return SizedBox(
                  key: ObjectKey(slot),
                  width: slot.diameter,
                  height: slot.diameter,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: slot.diameter * 0.12),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            WidgetsTextFlow(
                              end: upperSymbol,
                              duration: const Duration(milliseconds: 350),
                              style: slot.symbolStyle,
                              selectable: canSelect,
                            ),
                            if (slot.showPercentage)
                              WidgetsNumbersFlow(
                                prefix: value >= CoreDecimal.zero ? '+' : '',
                                end: text,
                                suffix: '%',
                                duration: const Duration(milliseconds: 350),
                                style: slot.percentStyle,
                                selectable: canSelect,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  void _sortBubbles() {
    _sortedBubbles = widget.bubbles.isEmpty
        ? const []
        : (List<WatchboardsMarketsWidgetsBubbleSlot>.of(widget.bubbles)..sort((a, b) => a.y.compareTo(b.y)));
  }

  void _uploadStaticColors(ui.FragmentShader shader) {
    shader
      ..setFloat(5, AppTheme.green.r)
      ..setFloat(6, AppTheme.green.g)
      ..setFloat(7, AppTheme.green.b)
      ..setFloat(8, AppTheme.green.a)
      ..setFloat(9, AppTheme.red.r)
      ..setFloat(10, AppTheme.red.g)
      ..setFloat(11, AppTheme.red.b)
      ..setFloat(12, AppTheme.red.a)
      ..setFloat(13, AppTheme.background.r)
      ..setFloat(14, AppTheme.background.g)
      ..setFloat(15, AppTheme.background.b)
      ..setFloat(16, AppTheme.background.a);
  }
}

class _WatchboardsMarketsWidgetsBubblePainter extends CustomPainter {
  final ui.FragmentShader shader;
  final List<WatchboardsMarketsWidgetsBubbleSlot> bubbles;
  final ValueNotifier<double> timeNotifier;
  final ValueGetter<Offset?> pointerGetter;
  final List<double> motions;
  final Paint _paint;

  _WatchboardsMarketsWidgetsBubblePainter({
    required this.shader,
    required this.bubbles,
    required this.timeNotifier,
    required this.pointerGetter,
    required this.motions,
  }) : _paint = Paint()..shader = shader,
       super(repaint: timeNotifier);

  @override
  void paint(Canvas canvas, Size size) {
    if (bubbles.isEmpty || size.isEmpty) return;

    final ptr = pointerGetter();

    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, timeNotifier.value)
      ..setFloat(3, ptr?.dx ?? -1000.0)
      ..setFloat(4, ptr?.dy ?? -1000.0);

    const batchSize = 9;

    for (int offset = 0; offset < bubbles.length; offset += batchSize) {
      double minX = double.infinity;
      double minY = double.infinity;
      double maxX = double.negativeInfinity;
      double maxY = double.negativeInfinity;

      for (int i = 0; i < batchSize; i++) {
        final base = 17 + (i * 4);
        final idx = offset + i;
        if (idx < bubbles.length) {
          final slot = bubbles[idx];
          final m = slot.index < motions.length ? motions[slot.index] : 1.0;
          final motionBucket = (m * 100.0).round().clamp(0, 100);
          final meta = slot.sign * ((slot.index * 200000.0) + (motionBucket * 1500.0) + slot.safeFlip);

          shader
            ..setFloat(base, slot.x)
            ..setFloat(base + 1, slot.y)
            ..setFloat(base + 2, slot.effectiveRadius)
            ..setFloat(base + 3, meta);

          final reach = slot.effectiveRadius + 26;
          minX = math.min(minX, slot.x - reach);
          minY = math.min(minY, slot.y - reach);
          maxX = math.max(maxX, slot.x + reach);
          maxY = math.max(maxY, slot.y + reach);
        } else {
          shader
            ..setFloat(base, 0.0)
            ..setFloat(base + 1, 0.0)
            ..setFloat(base + 2, 0.0)
            ..setFloat(base + 3, 0.0);
        }
      }

      final left = minX.clamp(0.0, size.width);
      final top = minY.clamp(0.0, size.height);
      final right = maxX.clamp(0.0, size.width);
      final bottom = maxY.clamp(0.0, size.height);

      if (right > left && bottom > top) {
        canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), _paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WatchboardsMarketsWidgetsBubblePainter oldDelegate) => bubbles != oldDelegate.bubbles;
}

class _WatchboardsMarketsWidgetsBubbleLabelsFlowDelegate extends FlowDelegate {
  final List<WatchboardsMarketsWidgetsBubbleSlot> bubbles;
  final ValueNotifier<double> timeNotifier;
  final ValueGetter<Offset?> pointerGetter;
  final List<double> motions;

  _WatchboardsMarketsWidgetsBubbleLabelsFlowDelegate({
    required this.bubbles,
    required this.timeNotifier,
    required this.pointerGetter,
    required this.motions,
  }) : super(repaint: timeNotifier);

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) {
    final d = bubbles[i].diameter;
    return BoxConstraints.tightFor(width: d, height: d);
  }

  @override
  bool shouldRelayout(covariant _WatchboardsMarketsWidgetsBubbleLabelsFlowDelegate oldDelegate) => bubbles != oldDelegate.bubbles;

  @override
  void paintChildren(FlowPaintingContext context) {
    final t = timeNotifier.value;
    final ptr = pointerGetter();
    final count = context.childCount;

    for (int i = 0; i < count; i++) {
      final slot = bubbles[i];
      final slotIndex = slot.index;
      final halfD = slot.diameter * 0.5;
      final motion = slotIndex < motions.length ? motions[slotIndex] : 1.0;

      double dx = 0.0;
      double dy = 0.0;

      if (motion > 0.001) {
        dx = math.sin(t * slot.speed + slot.phase) * slot.drift * motion;
        dy = math.cos(t * slot.speed * 0.78 + slot.phase) * slot.drift * motion;

        if (ptr != null) {
          final bx = slot.x + dx;
          final by = slot.y + dy;
          final pdx = bx - ptr.dx;
          final pdy = by - ptr.dy;
          final distSq = pdx * pdx + pdy * pdy;

          if (distSq < 22500.0 && distSq > 0.0001) {
            final dist = math.sqrt(distSq);
            final push = 1.0 - (dist / 150.0);
            final strength = push * push * 10.0 * motion;
            dx += (pdx / dist) * strength;
            dy += (pdy / dist) * strength;
          }
        }
      }

      context.paintChild(i, transform: Matrix4.translationValues((slot.x - halfD) + dx, (slot.y - halfD) + dy, 0.0));
    }
  }

  @override
  bool shouldRepaint(covariant _WatchboardsMarketsWidgetsBubbleLabelsFlowDelegate oldDelegate) => bubbles != oldDelegate.bubbles;
}
