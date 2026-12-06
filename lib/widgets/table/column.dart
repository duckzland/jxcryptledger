import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class WidgetsTableColumn extends DataColumn {
  WidgetsTableColumn({
    required Widget label,
    super.numeric = false,
    super.onSort,
    super.headingRowAlignment,
    this.fixedWidth,
  }) : super(
         label: WidgetsTableColumnRender(child: label),
       );

  final double? fixedWidth;
}

class WidgetsTableColumnRender extends SingleChildRenderObjectWidget {
  const WidgetsTableColumnRender({super.key, required super.child});

  @override
  WidgetsTableColumnRenderElement createRenderObject(BuildContext context) => WidgetsTableColumnRenderElement();
}

class WidgetsTableColumnRenderElement extends RenderProxyBox {}
