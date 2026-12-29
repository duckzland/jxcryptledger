import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

class WidgetsBackgroundsGridOrbs extends StatelessWidget {
  final Widget child;
  final Color backgroundColor;
  final Color primaryGlowColor;
  final Color secondaryGlowColor;
  final Color gridColor;
  final bool showGrid;
  final double gridSpacing;

  const WidgetsBackgroundsGridOrbs({
    super.key,
    required this.child,
    this.backgroundColor = AppTheme.background,
    this.primaryGlowColor = AppTheme.primary,
    this.secondaryGlowColor = AppTheme.primary,
    this.gridColor = AppTheme.separator,
    this.showGrid = true,
    this.gridSpacing = 36.0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: backgroundColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(top: -280, left: -280, child: _GlowOrb(size: 560, color: primaryGlowColor.withValues(alpha: 0.18))),

          Positioned(bottom: -280, right: -280, child: _GlowOrb(size: 560, color: secondaryGlowColor.withValues(alpha: 0.18))),

          if (showGrid)
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _SubtleGridPainter(spacing: gridSpacing, color: gridColor.withAlpha(65)),
                ),
              ),
            ),

          SafeArea(child: child),
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final double size;
  final Color color;

  const _GlowOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, Colors.transparent], stops: const [0.0, 0.7]),
        ),
      ),
    );
  }
}

class _SubtleGridPainter extends CustomPainter {
  final double spacing;
  final Color color;

  const _SubtleGridPainter({required this.spacing, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;

    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SubtleGridPainter oldDelegate) {
    return oldDelegate.spacing != spacing || oldDelegate.color != color;
  }
}
