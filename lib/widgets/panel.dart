import 'dart:ui' as ui;

import 'package:jxledger/app/shaders.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

class WidgetsPanel extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? background;
  final Color? borderColor;
  final bool frosted;

  const WidgetsPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.background,
    this.borderColor,
    this.frosted = true,
  });

  @override
  State<WidgetsPanel> createState() => _WidgetsPanelState();
}

class _WidgetsPanelState extends State<WidgetsPanel> {
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    if (widget.frosted) {
      _shader = AppShaders.get(
        'shaders/frosted.frag',
        onLoaded: (p) {
          if (mounted && _shader == null) {
            setState(() => _shader = p.fragmentShader());
          }
        },
      )?.fragmentShader();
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
    final baseBg = widget.background ?? AppTheme.panelBg;
    final baseBorder = widget.borderColor ?? AppTheme.separator;

    if (!widget.frosted) {
      return Container(
        clipBehavior: Clip.antiAlias,
        padding: widget.padding,
        decoration: ShapeDecoration(
          color: baseBg,
          shape: ContinuousRectangleBorder(
            side: BorderSide(color: baseBorder),
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: widget.child,
      );
    }

    final shader = _shader;
    if (shader == null) {
      return Padding(padding: widget.padding, child: widget.child);
    }

    final tint = baseBg.a < 0.95 ? baseBg : baseBg.withValues(alpha: 0.90);

    return RepaintBoundary(
      child: CustomPaint(
        painter: _FrostedPanelPainter(shader: shader, tintColor: tint, borderColor: baseBorder),
        child: Padding(padding: widget.padding, child: widget.child),
      ),
    );
  }
}

class _FrostedPanelPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final Color tintColor;
  final Color borderColor;

  const _FrostedPanelPainter({required this.shader, required this.tintColor, required this.borderColor});

  @override
  void paint(Canvas canvas, Size size) {
    final m = canvas.getTransform();
    final dpr = m[0] == 0 ? 1.0 : m[0];
    shader
      ..setFloat(0, size.width * dpr)
      ..setFloat(1, size.height * dpr)
      ..setFloat(2, tintColor.r)
      ..setFloat(3, tintColor.g)
      ..setFloat(4, tintColor.b)
      ..setFloat(5, tintColor.a)
      ..setFloat(6, borderColor.r)
      ..setFloat(7, borderColor.g)
      ..setFloat(8, borderColor.b)
      ..setFloat(9, borderColor.a);

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _FrostedPanelPainter oldDelegate) =>
      tintColor != oldDelegate.tintColor || borderColor != oldDelegate.borderColor;
}
