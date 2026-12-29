import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

class WidgetsBackgroundsPixelated extends StatefulWidget {
  final Color color;
  final double radius;
  final Duration duration;
  final Widget child;

  const WidgetsBackgroundsPixelated({
    super.key,
    required this.color,
    this.radius = 6.0,
    this.duration = const Duration(milliseconds: 800),
    required this.child,
  });

  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  static Future<void> warmUp() {
    if (_program != null) return Future.value();
    return _loading ??= ui.FragmentProgram.fromAsset('shaders/pixelated_bg.frag').then((p) {
      _program = p;
    });
  }

  @override
  State<WidgetsBackgroundsPixelated> createState() => _WidgetsBackgroundsPixelatedState();
}

class _WidgetsBackgroundsPixelatedState extends State<WidgetsBackgroundsPixelated> {
  Color? _previousColor;
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _ensureShader();
  }

  void _ensureShader() {
    final prog = WidgetsBackgroundsPixelated._program;
    if (prog != null) {
      _shader ??= prog.fragmentShader();
    } else {
      WidgetsBackgroundsPixelated.warmUp().then((_) {
        if (mounted && _shader == null) {
          setState(() {
            _shader = WidgetsBackgroundsPixelated._program?.fragmentShader();
          });
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant WidgetsBackgroundsPixelated oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.color != widget.color) {
      _previousColor = oldWidget.color;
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
    final previousColor = _previousColor;
    final dpr = MediaQuery.devicePixelRatioOf(context);


    if (previousColor == null || _shader == null) {
      return CustomPaint(
        painter: _SolidRoundedPainter(color: widget.color, radius: widget.radius),
        child: widget.child,
      );
    }

    return TweenAnimationBuilder<double>(
      key: ValueKey(widget.color),
      duration: widget.duration,
      tween: Tween<double>(begin: 0.0, end: 1.0),
      curve: Curves.linear,
      onEnd: () {
        if (_previousColor != null && mounted) {
          setState(() => _previousColor = null);
        }
      },
      builder: (context, progress, child) {
        return CustomPaint(
          painter: _PixelatedShaderPainter(
            shader: _shader!,
            sizeScale: dpr,
            radius: widget.radius,
            progress: progress,
            prevColor: previousColor,
            nextColor: widget.color,
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _SolidRoundedPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _SolidRoundedPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (radius > 0) {
      canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)), paint);
    } else {
      canvas.drawRect(Offset.zero & size, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SolidRoundedPainter oldDelegate) => color != oldDelegate.color || radius != oldDelegate.radius;
}

class _PixelatedShaderPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final double sizeScale;
  final double radius;
  final double progress;
  final Color prevColor;
  final Color nextColor;

  const _PixelatedShaderPainter({
    required this.shader,
    required this.sizeScale,
    required this.radius,
    required this.progress,
    required this.prevColor,
    required this.nextColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, sizeScale)
      ..setFloat(3, radius)
      ..setFloat(4, progress)
      ..setFloat(5, prevColor.r)
      ..setFloat(6, prevColor.g)
      ..setFloat(7, prevColor.b)
      ..setFloat(8, prevColor.a)
      ..setFloat(9, nextColor.r)
      ..setFloat(10, nextColor.g)
      ..setFloat(11, nextColor.b)
      ..setFloat(12, nextColor.a);

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _PixelatedShaderPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      prevColor != oldDelegate.prevColor ||
      nextColor != oldDelegate.nextColor ||
      radius != oldDelegate.radius ||
      sizeScale != oldDelegate.sizeScale;
}
