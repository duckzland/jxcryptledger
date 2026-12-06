import 'package:flutter/material.dart';
import 'base.dart';

class WidgetsVirtualizedTableMultiple<T> extends WidgetsVirtualizedTableBase<T> {
  final double positionTop;
  final bool lateRefresh;

  const WidgetsVirtualizedTableMultiple({
    super.key,
    required super.vController,
    required super.data,
    required super.rowBuilder,
    required super.columnCount,
    required super.childBuilder,
    required this.positionTop,
    super.headerHeight,
    super.rowHeight,
    super.topOffset,
    super.minHeight,
    super.background,
    super.loaderBuilder,
    super.viewportMultiplier,
    this.lateRefresh = false,
  });

  @override
  State<WidgetsVirtualizedTableMultiple<T>> createState() => _WidgetsVirtualizedTableMultipleState<T>();
}

class _WidgetsVirtualizedTableMultipleState<T> extends WidgetsVirtualizedTableBaseState<T, WidgetsVirtualizedTableMultiple<T>> {
  @override
  bool get shouldLateRefresh => widget.lateRefresh;

  @override
  (int, int) computeRawRange(ScrollPosition pos) {
    if (!pos.hasPixels || !pos.hasViewportDimension) {
      return (0, 0);
    }
    final top = pos.pixels - widget.positionTop - (widget.headerHeight + 12);
    final rawStart = (top / widget.rowHeight).floor();
    final rawEnd = ((top + pos.viewportDimension) / widget.rowHeight).ceil();
    return (rawStart, rawEnd);
  }
}
