import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../app/shaders.dart';
import '../../app/theme.dart';

class LavaBubbleNode {
  final double x;
  final double y;
  final double radius;
  final double sign;
  final double safeFlip;

  LavaBubbleNode({required this.x, required this.y, required this.radius, required bool isPositive, double flipTime = -10.0})
    : sign = isPositive ? 1.0 : -1.0,
      safeFlip = (flipTime + 11.0).clamp(1.0, 9999.0);
}

class WidgetsBackgroundsLavaBubbles extends StatefulWidget {
  final List<LavaBubbleNode> nodes;
  final ValueNotifier<double> timeNotifier;
  final ValueNotifier<Offset?> pointerNotifier;
  final ValueNotifier<List<double>> motionNotifier;

  const WidgetsBackgroundsLavaBubbles({
    super.key,
    required this.nodes,
    required this.timeNotifier,
    required this.pointerNotifier,
    required this.motionNotifier,
  });

  @override
  State<WidgetsBackgroundsLavaBubbles> createState() => _WidgetsBackgroundsLavaBubblesState();
}

class _WidgetsBackgroundsLavaBubblesState extends State<WidgetsBackgroundsLavaBubbles> {
  static const _asset = 'shaders/bubble.frag';
  ui.FragmentShader? _shader;
  late Listenable _repaintListenable;

  @override
  void initState() {
    super.initState();
    _repaintListenable = Listenable.merge([widget.timeNotifier, widget.pointerNotifier, widget.motionNotifier]);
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

  void _uploadStaticColors(ui.FragmentShader shader) {
    shader
      ..setFloat(5, AppTheme.green.r)
      ..setFloat(6, AppTheme.green.g)
      ..setFloat(7, AppTheme.green.b)
      ..setFloat(8, AppTheme.green.a)
      ..setFloat(9, AppTheme.profit.r)
      ..setFloat(10, AppTheme.profit.g)
      ..setFloat(11, AppTheme.profit.b)
      ..setFloat(12, AppTheme.profit.a)
      ..setFloat(13, AppTheme.red.r)
      ..setFloat(14, AppTheme.red.g)
      ..setFloat(15, AppTheme.red.b)
      ..setFloat(16, AppTheme.red.a)
      ..setFloat(17, AppTheme.loss.r)
      ..setFloat(18, AppTheme.loss.g)
      ..setFloat(19, AppTheme.loss.b)
      ..setFloat(20, AppTheme.loss.a)
      ..setFloat(21, AppTheme.background.r)
      ..setFloat(22, AppTheme.background.g)
      ..setFloat(23, AppTheme.background.b)
      ..setFloat(24, AppTheme.background.a);
  }

  @override
  void didUpdateWidget(covariant WidgetsBackgroundsLavaBubbles oldWidget) {
    super.didUpdateWidget(oldWidget);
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
          nodes: widget.nodes,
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
      shader.setFloat(25, offset.toDouble());

      double minX = double.infinity;
      double minY = double.infinity;
      double maxX = double.negativeInfinity;
      double maxY = double.negativeInfinity;

      for (int i = 0; i < batchSize; i++) {
        final base = 26 + (i * 4);
        final idx = offset + i;
        if (idx < nodes.length) {
          final node = nodes[idx];
          final m = idx < motions.length ? motions[idx] : 1.0;
          final motionBucket = (m * 100.0).round().clamp(0, 100);
          final meta = node.sign * (motionBucket * 10000.0 + node.safeFlip);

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
