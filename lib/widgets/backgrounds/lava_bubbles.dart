import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../app/shaders.dart';
import '../../app/theme.dart';

class LavaBubbleNode {
  final double x;
  final double y;
  final double radius;
  final bool isPositive;
  final double flipTime;

  const LavaBubbleNode({required this.x, required this.y, required this.radius, required this.isPositive, this.flipTime = -10.0});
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

  @override
  void initState() {
    super.initState();
    _shader = AppShaders.get(
      _asset,
      onLoaded: (p) {
        if (mounted && _shader == null) {
          setState(() => _shader = p.fragmentShader());
        }
      },
    )?.fragmentShader();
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

  _LavaBubblesPainter({
    required this.shader,
    required this.nodes,
    required this.timeNotifier,
    required this.pointerNotifier,
    required this.motionNotifier,
  }) : super(repaint: Listenable.merge([timeNotifier, pointerNotifier, motionNotifier]));

  @override
  void paint(Canvas canvas, Size size) {
    if (nodes.isEmpty) return;

    final ptr = pointerNotifier.value;
    final motions = motionNotifier.value;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, timeNotifier.value)
      ..setFloat(3, ptr?.dx ?? -1000.0)
      ..setFloat(4, ptr?.dy ?? -1000.0)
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

    final rect = Offset.zero & size;
    final paint = Paint()..shader = shader;
    const batchSize = 9;

    for (int offset = 0; offset < nodes.length; offset += batchSize) {
      shader.setFloat(25, offset.toDouble());

      for (int i = 0; i < batchSize; i++) {
        final base = 26 + (i * 4);
        final idx = offset + i;
        if (idx < nodes.length) {
          final node = nodes[idx];
          final m = idx < motions.length ? motions[idx] : 1.0;
          final motionBucket = (m * 100.0).round().clamp(0, 100);
          final safeFlip = (node.flipTime + 11.0).clamp(1.0, 9999.0);
          final meta = (node.isPositive ? 1.0 : -1.0) * (motionBucket * 10000.0 + safeFlip);

          shader
            ..setFloat(base, node.x)
            ..setFloat(base + 1, node.y)
            ..setFloat(base + 2, node.radius)
            ..setFloat(base + 3, meta);
        } else {
          shader
            ..setFloat(base, 0.0)
            ..setFloat(base + 1, 0.0)
            ..setFloat(base + 2, 0.0)
            ..setFloat(base + 3, 0.0);
        }
      }

      canvas.drawRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LavaBubblesPainter oldDelegate) => nodes != oldDelegate.nodes;
}
