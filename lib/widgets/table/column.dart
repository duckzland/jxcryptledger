import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class WidgetsTableColumn {
  const WidgetsTableColumn({required this.label, this.numeric = false, this.onSort, this.headingRowAlignment, this.fixedWidth});

  final Widget label;
  final bool numeric;
  final void Function(int columnIndex, bool ascending)? onSort;
  final MainAxisAlignment? headingRowAlignment;
  final double? fixedWidth;
}

class WidgetsTableColumnRender extends SingleChildRenderObjectWidget {
  const WidgetsTableColumnRender({super.key, required super.child});

  @override
  WidgetsTableColumnRenderElement createRenderObject(BuildContext context) => WidgetsTableColumnRenderElement();
}

class WidgetsTableColumnRenderElement extends RenderProxyBox {}
