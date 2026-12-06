import 'package:flutter/material.dart';
import 'base.dart';

class WidgetsVirtualizedTableSingle<T> extends WidgetsVirtualizedTableBase<T> {
  const WidgetsVirtualizedTableSingle({
    super.key,
    required super.vController,
    required super.data,
    required super.rowBuilder,
    required super.columnCount,
    required super.childBuilder,
    super.headerHeight,
    super.rowHeight,
    super.topOffset = 0.0,
    super.minHeight,
    super.background,
    super.loaderBuilder,
    super.viewportMultiplier,
  });

  @override
  State<WidgetsVirtualizedTableSingle<T>> createState() => _WidgetsVirtualizedTableSingleState<T>();
}

class _WidgetsVirtualizedTableSingleState<T> extends WidgetsVirtualizedTableBaseState<T, WidgetsVirtualizedTableSingle<T>> {
  @override
  (int, int) computeRawRange(ScrollPosition pos) {
    final top = pos.pixels;
    final rawStart = (top / widget.rowHeight).floor();
    final rawEnd = ((top + pos.viewportDimension - (widget.headerHeight + 12)) / widget.rowHeight).ceil();
    return (rawStart, rawEnd);
  }
}
