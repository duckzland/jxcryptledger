import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

class WidgetsBackgroundsPixelated extends StatefulWidget {
  final Color color;
  final Color borderColor;
  final double borderWidth;
  final double radius;
  final Duration duration;
  final Widget child;

  const WidgetsBackgroundsPixelated({
    super.key,
    required this.color,
    required this.child,
    this.borderColor = Colors.transparent,
    this.borderWidth = 1.0,
    this.radius = 6.0,
    this.duration = const Duration(milliseconds: 800),
  });

  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  static Future<void> warmUp() {
    if (_program != null) return Future.value();
    return _loading ??= ui.FragmentProgram.fromAsset('shaders/pixelated.frag').then((p) {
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
    final shader = _shader;
    if (shader == null) return widget.child;

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final previousColor = _previousColor;

    if (previousColor == null) {
      return CustomPaint(
        painter: _PixelatedShaderPainter(
          shader: shader,
          sizeScale: dpr,
          radius: widget.radius,
          progress: 1.0,
          prevColor: widget.color,
          nextColor: widget.color,
          borderColor: widget.borderColor,
          borderWidth: widget.borderWidth,
        ),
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
            shader: shader,
            sizeScale: dpr,
            radius: widget.radius,
            progress: progress,
            prevColor: previousColor,
            nextColor: widget.color,
            borderColor: widget.borderColor,
            borderWidth: widget.borderWidth,
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _PixelatedShaderPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final double sizeScale;
  final double radius;
  final double progress;
  final Color prevColor;
  final Color nextColor;
  final Color borderColor;
  final double borderWidth;

  const _PixelatedShaderPainter({
    required this.shader,
    required this.sizeScale,
    required this.radius,
    required this.progress,
    required this.prevColor,
    required this.nextColor,
    required this.borderColor,
    required this.borderWidth,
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
      ..setFloat(12, nextColor.a)
      ..setFloat(13, borderColor.r)
      ..setFloat(14, borderColor.g)
      ..setFloat(15, borderColor.b)
      ..setFloat(16, borderColor.a)
      ..setFloat(17, borderWidth);

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _PixelatedShaderPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      prevColor != oldDelegate.prevColor ||
      nextColor != oldDelegate.nextColor ||
      borderColor != oldDelegate.borderColor ||
      borderWidth != oldDelegate.borderWidth ||
      radius != oldDelegate.radius ||
      sizeScale != oldDelegate.sizeScale;
}
