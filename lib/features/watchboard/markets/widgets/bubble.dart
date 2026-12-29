import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../app/shaders.dart';
import '../../../../app/theme.dart';
import '../../../../core/decimal.dart';
import '../../../../widgets/numbers/flow.dart';
import '../../../../widgets/text/flow.dart';
import '../model.dart';

class LavaBubbleNode {
  final int slotIndex;
  final double x;
  final double y;
  final double radius;
  final double sign;
  final double safeFlip;

  LavaBubbleNode({
    required this.slotIndex,
    required this.x,
    required this.y,
    required this.radius,
    required bool isPositive,
    double flipTime = -10.0,
  }) : sign = isPositive ? 1.0 : -1.0,
       safeFlip = (flipTime + 11.0).clamp(1.0, 1499.0);
}

class WatchboardsMarketsWidgetsBubbleBackground extends StatefulWidget {
  final List<LavaBubbleNode> nodes;
  final ValueNotifier<double> timeNotifier;
  final ValueNotifier<Offset?> pointerNotifier;
  final ValueNotifier<List<double>> motionNotifier;

  const WatchboardsMarketsWidgetsBubbleBackground({
    super.key,
    required this.nodes,
    required this.timeNotifier,
    required this.pointerNotifier,
    required this.motionNotifier,
  });

  @override
  State<WatchboardsMarketsWidgetsBubbleBackground> createState() => _WatchboardsMarketsWidgetsBubbleBackgroundState();
}

class _WatchboardsMarketsWidgetsBubbleBackgroundState extends State<WatchboardsMarketsWidgetsBubbleBackground> {
  static const _asset = 'shaders/bubble.frag';
  ui.FragmentShader? _shader;
  late Listenable _repaintListenable;
  List<LavaBubbleNode> _sortedNodes = const [];

  @override
  void initState() {
    super.initState();
    _repaintListenable = Listenable.merge([widget.timeNotifier, widget.pointerNotifier, widget.motionNotifier]);
    _sortNodes();
    final prog = AppShaders.get(
      _asset,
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

  void _sortNodes() {
    if (widget.nodes.isEmpty) {
      _sortedNodes = const [];
      return;
    }
    _sortedNodes = List<LavaBubbleNode>.of(widget.nodes)..sort((a, b) => a.y.compareTo(b.y));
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

  @override
  void didUpdateWidget(covariant WatchboardsMarketsWidgetsBubbleBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.nodes != widget.nodes) {
      _sortNodes();
    }
    if (oldWidget.timeNotifier != widget.timeNotifier ||
        oldWidget.pointerNotifier != widget.pointerNotifier ||
        oldWidget.motionNotifier != widget.motionNotifier) {
      _repaintListenable = Listenable.merge([widget.timeNotifier, widget.pointerNotifier, widget.motionNotifier]);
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
    if (shader == null) return const SizedBox.expand();

    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _LavaBubblesPainter(
          shader: shader,
          nodes: _sortedNodes,
          timeNotifier: widget.timeNotifier,
          pointerNotifier: widget.pointerNotifier,
          motionNotifier: widget.motionNotifier,
          repaint: _repaintListenable,
        ),
      ),
    );
  }
}

class _LavaBubblesPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final List<LavaBubbleNode> nodes;
  final ValueNotifier<double> timeNotifier;
  final ValueNotifier<Offset?> pointerNotifier;
  final ValueNotifier<List<double>> motionNotifier;
  final Paint _paint;

  _LavaBubblesPainter({
    required this.shader,
    required this.nodes,
    required this.timeNotifier,
    required this.pointerNotifier,
    required this.motionNotifier,
    required Listenable repaint,
  }) : _paint = Paint()..shader = shader,
       super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    if (nodes.isEmpty || size.isEmpty) return;

    final ptr = pointerNotifier.value;
    final motions = motionNotifier.value;

    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, timeNotifier.value)
      ..setFloat(3, ptr?.dx ?? -1000.0)
      ..setFloat(4, ptr?.dy ?? -1000.0);

    const batchSize = 9;
    const pad = 26.0;

    for (int offset = 0; offset < nodes.length; offset += batchSize) {
      double minX = double.infinity;
      double minY = double.infinity;
      double maxX = double.negativeInfinity;
      double maxY = double.negativeInfinity;

      for (int i = 0; i < batchSize; i++) {
        final base = 17 + (i * 4);
        final idx = offset + i;
        if (idx < nodes.length) {
          final node = nodes[idx];
          final m = node.slotIndex < motions.length ? motions[node.slotIndex] : 1.0;
          final motionBucket = (m * 100.0).round().clamp(0, 100);
          final meta = node.sign * ((node.slotIndex * 200000.0) + (motionBucket * 1500.0) + node.safeFlip);

          shader
            ..setFloat(base, node.x)
            ..setFloat(base + 1, node.y)
            ..setFloat(base + 2, node.radius)
            ..setFloat(base + 3, meta);

          final reach = node.radius + pad;
          minX = math.min(minX, node.x - reach);
          minY = math.min(minY, node.y - reach);
          maxX = math.max(maxX, node.x + reach);
          maxY = math.max(maxY, node.y + reach);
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
  bool shouldRepaint(covariant _LavaBubblesPainter oldDelegate) => nodes != oldDelegate.nodes;
}

class WatchboardsMarketsWidgetsBubble extends StatelessWidget {
  final MarketsModel tx;
  final double diameter;
  final bool showPercentage;
  final bool isHovered;
  final TextStyle symbolStyle;
  final TextStyle percentStyle;
  final CoreDecimal value;
  final String text;

  static const _maxExtraRadius = 10.0;
  static const _flowDuration = Duration(milliseconds: 350);

  const WatchboardsMarketsWidgetsBubble({
    super.key,
    required this.tx,
    required this.diameter,
    required this.showPercentage,
    required this.isHovered,
    required this.symbolStyle,
    required this.percentStyle,
    required this.value,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final upperSymbol = tx.symbol.toUpperCase();
    final canSelect = showPercentage && isHovered;

    return SizedBox(
      width: diameter,
      height: diameter,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: diameter * 0.12),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                WidgetsTextFlow(end: upperSymbol, duration: _flowDuration, style: symbolStyle, selectable: canSelect),
                if (showPercentage)
                  WidgetsNumbersFlow(
                    prefix: value >= CoreDecimal.zero ? '+' : '',
                    end: text,
                    suffix: '%',
                    duration: _flowDuration,
                    style: percentStyle,
                    selectable: canSelect,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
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
