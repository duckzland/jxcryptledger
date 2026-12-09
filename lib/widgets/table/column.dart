import 'package:material_ui/material_ui.dart';

class WidgetsTableColumn {
  const WidgetsTableColumn({required this.label, this.numeric = false, this.onSort, this.headingRowAlignment, this.fixedWidth});

  final Widget label;
  final bool numeric;
  final void Function(int columnIndex, bool ascending)? onSort;
  final MainAxisAlignment? headingRowAlignment;
  final double? fixedWidth;
}
