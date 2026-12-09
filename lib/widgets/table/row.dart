import 'package:material_ui/material_ui.dart';

class WidgetsTableRow {
  const WidgetsTableRow({
    this.key,

    this.selected = false,
    this.onSelectChanged,
    this.decoration,
    required this.cells,
    this.specificRowHeight,
    this.onTap,
  });

  final LocalKey? key;
  final bool selected;
  final ValueChanged<bool?>? onSelectChanged;
  final Decoration? decoration;
  final List<Widget> cells;
  final double? specificRowHeight;
  final GestureTapCallback? onTap;
}
