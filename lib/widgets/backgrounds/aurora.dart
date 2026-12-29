import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

class WidgetsBackgroundsAuroraGrid extends StatefulWidget {
  final Widget child;
  final Color backgroundColor;
  final Color primaryGlowColor;
  final Color secondaryGlowColor;
  final Color gridColor;
  final bool animate;
  final int targetFps;

  const WidgetsBackgroundsAuroraGrid({
    super.key,
    required this.child,
    this.backgroundColor = AppTheme.background,
    this.primaryGlowColor = AppTheme.primary,
    this.secondaryGlowColor = AppTheme.primary,
    this.gridColor = AppTheme.separator,
    this.animate = true,
    this.targetFps = 24,
  });

  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  static Future<void> warmUp() {
    if (_program != null) return Future.value();
    return _loading ??= ui.FragmentProgram.fromAsset('shaders/aurora.frag').then((p) {
      _program = p;
    });
  }

  @override
  State<WidgetsBackgroundsAuroraGrid> createState() => _WidgetsBackgroundsAuroraGridState();
}

class _WidgetsBackgroundsAuroraGridState extends State<WidgetsBackgroundsAuroraGrid> {
  final ValueNotifier<double> _timeNotifier = ValueNotifier<double>(0.0);
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timer;
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    final prog = WidgetsBackgroundsAuroraGrid._program;
    if (prog != null) {
      _shader = prog.fragmentShader();
    } else {
      WidgetsBackgroundsAuroraGrid.warmUp().then((_) {
        if (mounted && _shader == null) {
          setState(() {
            _shader = WidgetsBackgroundsAuroraGrid._program?.fragmentShader();
          });
        }
      });
    }

    if (widget.animate) {
      _startTicker();
    }
  }

  void _startTicker() {
    _stopwatch.start();
    final intervalMs = (1000 / widget.targetFps.clamp(1, 60)).round();
    _timer ??= Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      if (!mounted || !widget.animate) return;
      _timeNotifier.value = _stopwatch.elapsedMilliseconds / 1000.0;
    });
  }

  void _stopTicker() {
    _timer?.cancel();
    _timer = null;
    _stopwatch.stop();
  }

  @override
  void didUpdateWidget(covariant WidgetsBackgroundsAuroraGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate != oldWidget.animate) {
      if (widget.animate) {
        _startTicker();
      } else {
        _stopTicker();
      }
    }
  }

  @override
  void dispose() {
    _stopTicker();
    _timeNotifier.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;

    return Container(
      color: widget.backgroundColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (shader != null)
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _AuroraGridPainter(
                    shader: shader,
                    timeNotifier: _timeNotifier,
                    bgColor: widget.backgroundColor,
                    primaryColor: widget.primaryGlowColor,
                    secondaryColor: widget.secondaryGlowColor,
                    gridColor: widget.gridColor,
                  ),
                ),
              ),
            ),
          SafeArea(child: widget.child),
        ],
      ),
    );
  }
}

class _AuroraGridPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final ValueNotifier<double> timeNotifier;
  final Color bgColor;
  final Color primaryColor;
  final Color secondaryColor;
  final Color gridColor;

  _AuroraGridPainter({
    required this.shader,
    required this.timeNotifier,
    required this.bgColor,
    required this.primaryColor,
    required this.secondaryColor,
    required this.gridColor,
  }) : super(repaint: timeNotifier);

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, timeNotifier.value)
      ..setFloat(3, bgColor.r)
      ..setFloat(4, bgColor.g)
      ..setFloat(5, bgColor.b)
      ..setFloat(6, bgColor.a)
      ..setFloat(7, primaryColor.r)
      ..setFloat(8, primaryColor.g)
      ..setFloat(9, primaryColor.b)
      ..setFloat(10, primaryColor.a)
      ..setFloat(11, secondaryColor.r)
      ..setFloat(12, secondaryColor.g)
      ..setFloat(13, secondaryColor.b)
      ..setFloat(14, secondaryColor.a)
      ..setFloat(15, gridColor.r)
      ..setFloat(16, gridColor.g)
      ..setFloat(17, gridColor.b)
      ..setFloat(18, gridColor.a);

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _AuroraGridPainter oldDelegate) =>
      bgColor != oldDelegate.bgColor ||
      primaryColor != oldDelegate.primaryColor ||
      secondaryColor != oldDelegate.secondaryColor ||
      gridColor != oldDelegate.gridColor;
}
