import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import 'list.dart';

class WidgetsVirtualizedTree extends WidgetsVirtualizedList {
  final int Function(int index) depthBuilder;
  final String Function(int index) idBuilder;
  final String? Function(int index) parentIdBuilder;
  final double indentWidth;
  final Color? lineColor;
  final double strokeWidth;

  const WidgetsVirtualizedTree({
    super.key,
    required super.controller,
    required super.itemCount,
    super.itemHeightBuilder,
    required super.itemBuilder,
    required this.depthBuilder,
    required this.idBuilder,
    required this.parentIdBuilder,
    super.pager = true,
    super.separatorHeight = 0.0,
    super.sameHeight = false,
    super.pagerHeights = const [],
    this.indentWidth = 24.0,
    this.lineColor,
    this.strokeWidth = 1.5,
  });

  @override
  State<WidgetsVirtualizedList> createState() => _WidgetsVirtualizedTreeState();
}

class _WidgetsVirtualizedTreeState extends State<WidgetsVirtualizedList> {
  @override
  WidgetsVirtualizedTree get widget => super.widget as WidgetsVirtualizedTree;

  List<int> _depths = const [];
  List<bool> _hasChildren = const [];
  List<bool> _isLastChild = const [];
  List<List<bool>> _ancestorContinues = const [];

  @override
  void initState() {
    super.initState();
    _computeTreeLines();
  }

  @override
  void didUpdateWidget(covariant WidgetsVirtualizedList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _computeTreeLines();
  }

  double _heightForIndex(int index) {
    if (widget.sameHeight) {
      return widget.pagerHeights.isNotEmpty ? widget.pagerHeights.first : 0.0;
    }
    return widget.itemHeightBuilder?.call(index, 0) ?? 0.0;
  }

  void _computeTreeLines() {
    final count = widget.itemCount;
    _depths = List<int>.filled(count, 0);
    _hasChildren = List<bool>.filled(count, false);
    _isLastChild = List<bool>.filled(count, true);
    _ancestorContinues = List<List<bool>>.filled(count, const []);

    final lastIndexForParent = <String, int>{};
    final parentsWithKids = <String>{};

    for (var i = 0; i < count; i++) {
      if (_heightForIndex(i) == 0.0) continue;
      _depths[i] = widget.depthBuilder(i);
      final pid = widget.parentIdBuilder(i);
      if (pid != null && pid.isNotEmpty && pid != '0') {
        lastIndexForParent[pid] = i;
        parentsWithKids.add(pid);
      }
    }

    final activeBranches = <int, bool>{};

    for (var i = 0; i < count; i++) {
      final depth = _depths[i];
      _hasChildren[i] = parentsWithKids.contains(widget.idBuilder(i));

      if (depth == 0) {
        activeBranches.clear();
        continue;
      }

      final pid = widget.parentIdBuilder(i)!;
      final isLast = lastIndexForParent[pid] == i;
      _isLastChild[i] = isLast;
      _ancestorContinues[i] = [for (var d = 1; d < depth; d++) activeBranches[d] ?? false];
      activeBranches[depth] = !isLast;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.lineColor ?? AppTheme.treeConnector;
    final maxDepth = _depths.isEmpty ? 0 : _depths.reduce(math.max);

    const double minCardWidth = 260.0;
    final double minTotalWidth = (maxDepth * widget.indentWidth) + minCardWidth;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double contentWidth = math.max(constraints.maxWidth, minTotalWidth);

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: contentWidth,
            child: WidgetsVirtualizedList(
              controller: widget.controller,
              itemCount: widget.itemCount,
              separatorHeight: widget.separatorHeight,
              itemHeightBuilder: widget.itemHeightBuilder,
              sameHeight: widget.sameHeight,
              pagerHeights: widget.pagerHeights,
              pager: widget.pager,
              pagerX: 0,
              itemBuilder: (context, index, itemTop, itemHeight) {
                if (itemHeight == 0.0) {
                  return const SizedBox.shrink();
                }

                final depth = _depths[index];
                final double indent = depth * widget.indentWidth;

                final double maxAllowedWidth = math.max(700.0, constraints.maxWidth);
                final double rightPad = math.max(0.0, (contentWidth - indent) - maxAllowedWidth);
                final double pad = constraints.maxWidth > 1000 && widget.pager ? 40 : 0;

                return CustomPaint(
                  painter: _TreeLinePainter(
                    depth: depth,
                    hasChildren: _hasChildren[index],
                    isLastChild: _isLastChild[index],
                    ancestorContinues: _ancestorContinues[index],
                    indentWidth: widget.indentWidth,
                    separatorHeight: widget.separatorHeight,
                    color: color,
                    strokeWidth: widget.strokeWidth,
                    offsetX: pad,
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(left: indent + pad, right: rightPad),
                    child: widget.itemBuilder(context, index, itemTop, itemHeight),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _TreeLinePainter extends CustomPainter {
  final int depth;
  final bool hasChildren;
  final bool isLastChild;
  final List<bool> ancestorContinues;
  final double indentWidth;
  final double offsetX;
  final double separatorHeight;
  final Color color;
  final double strokeWidth;

  _TreeLinePainter({
    required this.depth,
    required this.hasChildren,
    required this.isLastChild,
    required this.ancestorContinues,
    required this.indentWidth,
    required this.separatorHeight,
    required this.color,
    required this.strokeWidth,
    required this.offsetX,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final cardHeight = size.height - separatorHeight;
    final midY = cardHeight / 2;

    if (hasChildren) {
      final trunkX = (depth + 0.5) * indentWidth + offsetX;
      canvas.drawLine(Offset(trunkX, cardHeight), Offset(trunkX, size.height), paint);
    }

    if (depth == 0) return;

    for (var i = 0; i < ancestorContinues.length; i++) {
      if (ancestorContinues[i]) {
        final x = (i + 0.5) * indentWidth + offsetX;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
    }

    final branchX = (depth - 0.5) * indentWidth + offsetX;
    final endX = depth * indentWidth + offsetX;

    canvas.drawLine(Offset(branchX, 0), Offset(branchX, isLastChild ? midY : size.height), paint);
    canvas.drawLine(Offset(branchX, midY), Offset(endX, midY), paint);
  }

  @override
  bool shouldRepaint(covariant _TreeLinePainter old) =>
      old.depth != depth || old.hasChildren != hasChildren || old.isLastChild != isLastChild || old.color != color;
}
