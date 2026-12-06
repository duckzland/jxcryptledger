import 'package:flutter/material.dart';

class WidgetsTableRow extends DataRow {
  const WidgetsTableRow({
    super.key,
    super.selected = false,
    super.onSelectChanged,
    super.color,
    this.decoration,
    required super.cells,
    this.specificRowHeight,
    this.onTap,
  });

  final Decoration? decoration;
  final double? specificRowHeight;
  final GestureTapCallback? onTap;
}
