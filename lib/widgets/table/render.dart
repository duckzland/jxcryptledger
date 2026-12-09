import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;

class WidgetsTableRender extends SingleChildRenderObjectWidget {
  const WidgetsTableRender({super.key, required super.child});

  @override
  WidgetsTableColumnRenderElement createRenderObject(BuildContext context) => WidgetsTableColumnRenderElement();
}

class WidgetsTableColumnRenderElement extends RenderProxyBox {}
