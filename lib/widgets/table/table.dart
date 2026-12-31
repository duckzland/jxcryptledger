import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import 'column.dart';
import 'render.dart';
import 'row.dart';

class WidgetsTable extends StatelessWidget {
  const WidgetsTable({
    super.key,
    required this.columns,
    required this.rows,
    this.footers = const <WidgetsTableRow>[],
    this.sortColumnIndex,
    this.sortAscending = true,
    this.onSelectAll,
    this.isAllSelected,
    this.showCheckbox = true,
    this.showHeader = true,
    this.showFooter = true,
    this.headingRowHeight = AppTheme.tableHeadingRowHeight,
    this.rowHeight = AppTheme.tableWidgetsTableRowMinHeight,
    this.minWidth = 1200,
    this.vController,
    this.hController,
    this.empty,
  });

  final List<WidgetsTableColumn> columns;
  final List<WidgetsTableRow> rows;
  final List<WidgetsTableRow> footers;
  final int? sortColumnIndex;
  final bool sortAscending;
  final ValueSetter<bool?>? onSelectAll;
  final bool? Function()? isAllSelected;
  final bool showCheckbox;
  final bool showHeader;
  final bool showFooter;
  final double headingRowHeight;
  final double rowHeight;
  final double? minWidth;
  final ScrollController? vController;
  final ScrollController? hController;
  final Widget? empty;

  static const _headingRowKey = ValueKey('heading_row');

  static const _rowBorder = Border(
    bottom: BorderSide(color: AppTheme.divider, width: AppTheme.tableDividerThickness),
  );

  static const _footerBorder = Border(
    top: BorderSide(color: AppTheme.divider, width: AppTheme.tableDividerThickness),
  );

  static const _cellPadding = EdgeInsetsDirectional.only(
    start: AppTheme.tableHorizontalMargin / 2.0,
    end: AppTheme.tableHorizontalMargin / 2.0,
    top: AppTheme.tableColumnSpacing / 2.0,
    bottom: AppTheme.tableColumnSpacing / 2.0,
  );

  bool? get _headingChecked {
    if (!showCheckbox) return false;
    if (isAllSelected != null) return isAllSelected!();

    final selectable = rows.where((r) => r.onSelectChanged != null).toList();
    if (selectable.isEmpty) return false;
    if (selectable.every((r) => r.selected)) return true;
    if (selectable.any((r) => r.selected)) return null;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final checkBoxWidth = showCheckbox ? AppTheme.tableHorizontalMargin + Checkbox.width + AppTheme.tableHorizontalMargin / 2.0 : 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final widths = _calculateWidgetsTableColumnSizes(constraints, checkBoxWidth);
        final widthsAsMap = <int, TableColumnWidth>{
          if (showCheckbox) 0: FixedColumnWidth(checkBoxWidth),
          for (int i = 0; i < widths.length; i++) i + (showCheckbox ? 1 : 0): FixedColumnWidth(widths[i]),
        };

        return Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            controller: hController,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: checkBoxWidth + widths.fold<double>(0.0, (sum, w) => sum + w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showHeader)
                    SizedBox(
                      height: AppTheme.tableHeadingRowHeight,
                      child: WidgetsTableRender(
                        child: Table(
                          columnWidths: widthsAsMap,
                          children: _buildRows(headers: columns),
                        ),
                      ),
                    ),
                  Flexible(
                    fit: FlexFit.tight,
                    child: (rows.isEmpty)
                        ? empty ?? const SizedBox.shrink()
                        : SingleChildScrollView(
                            controller: vController,
                            scrollDirection: Axis.vertical,
                            child: Table(
                              columnWidths: widthsAsMap,
                              children: _buildRows(content: rows),
                            ),
                          ),
                  ),
                  if (showFooter && footers.isNotEmpty)
                    Table(
                      columnWidths: widthsAsMap,
                      children: _buildRows(footers: footers),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCheckbox({required bool? checked, required ValueChanged<bool?>? onTap, required bool tristate, required double height}) {
    return Container(
      alignment: Alignment.center,
      constraints: BoxConstraints(minHeight: height, maxHeight: height),
      padding: const EdgeInsetsDirectional.only(start: AppTheme.tableHorizontalMargin, end: AppTheme.tableHorizontalMargin / 2.0),
      child: Checkbox(value: checked, onChanged: onTap, tristate: tristate),
    );
  }

  Widget _buildCell({
    required Widget label,
    GestureTapCallback? onTap,
    VoidCallback? onSelect,
    VoidCallback? onSort,
    bool? sorted,
    bool? ascending,
    double? height,
    TextStyle? textStyle,
  }) {
    textStyle ??= AppTheme.tableDataTextStyle;
    height ??= rowHeight;

    Widget child = DefaultTextStyle(style: textStyle, child: label);

    if (onSort != null && sorted != null && ascending != null && sorted) {
      child = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.start,
        spacing: 2,
        children: [child, ascending ? const Icon(Icons.arrow_upward, size: 16.0) : const Icon(Icons.arrow_downward, size: 16.0)],
      );
    }

    Widget cell = Container(
      padding: _cellPadding,
      constraints: BoxConstraints(minHeight: height, maxHeight: height),
      alignment: AlignmentDirectional.centerStart,
      child: child,
    );

    if (onSort != null || onSelect != null || onTap != null) {
      cell = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(onTap: onTap ?? onSort ?? onSelect, behavior: HitTestBehavior.translucent, child: cell),
      );
    }

    return cell;
  }

  TableRow _buildRow({LocalKey? key, Decoration? decoration, Widget? checkbox, required Widget? Function(int i) cell}) {
    return TableRow(
      key: key,
      decoration: decoration,
      children: [
        if (showCheckbox) checkbox ?? SizedBox(height: headingRowHeight),
        for (int i = 0; i < columns.length; i++) cell(i) ?? SizedBox(height: headingRowHeight),
      ],
    );
  }

  List<TableRow> _buildRows({List<WidgetsTableColumn>? headers, List<WidgetsTableRow>? content, List<WidgetsTableRow>? footers}) {
    return [
      if (headers != null)
        _buildRow(
          key: _headingRowKey,
          decoration: const BoxDecoration(border: _rowBorder, color: AppTheme.tableHeaderBg),
          checkbox: _buildCheckbox(
            checked: _headingChecked,
            onTap: (checked) => onSelectAll?.call(checked),
            tristate: true,
            height: headingRowHeight,
          ),
          cell: (i) => headers.length > i
              ? _buildCell(
                  label: headers[i].label,
                  onSort: headers[i].onSort != null ? () => headers[i].onSort?.call(i, sortColumnIndex != i || !sortAscending) : null,
                  sorted: i == sortColumnIndex,
                  ascending: sortAscending,
                  height: AppTheme.tableHeadingRowHeight,
                  textStyle: AppTheme.tableHeadingTextStyle,
                )
              : null,
        ),
      if (content != null)
        for (final (n, item) in content.indexed)
          _buildRow(
            key: ValueKey("${item.key}-$n"),
            decoration: BoxDecoration(
              border: n < content.length - 1 ? _rowBorder : null,
              color: item.selected ? AppTheme.tableSelectedBg : AppTheme.tableRowBg,
            ),
            checkbox: _buildCheckbox(
              checked: item.selected,
              onTap: item.onSelectChanged,
              tristate: false,
              height: item.specificRowHeight ?? rowHeight,
            ),
            cell: (i) => item.cells.length > i
                ? _buildCell(
                    height: item.specificRowHeight,
                    label: item.cells[i],
                    onTap: item.onTap,
                    onSelect: () => item.onSelectChanged?.call(!item.selected),
                  )
                : null,
          ),
      if (footers != null)
        for (final (n, footer) in footers.indexed)
          _buildRow(
            key: ValueKey('footer_row-$n'),
            decoration: const BoxDecoration(border: _footerBorder, color: AppTheme.tableHeaderBg),
            cell: (i) => footer.cells.length > i
                ? _buildCell(label: footer.cells[i], height: headingRowHeight, textStyle: AppTheme.tableFooterTextStyle)
                : null,
          ),
    ];
  }

  List<double> _calculateWidgetsTableColumnSizes(BoxConstraints constraints, double checkBoxWidth) {
    const margin = AppTheme.tableHorizontalMargin;
    final baseWidth = minWidth != null && constraints.maxWidth < minWidth! ? minWidth! : constraints.maxWidth;
    final leftMargin = checkBoxWidth > 0 ? margin / 2 : margin;
    final sideMargins = checkBoxWidth + leftMargin + margin;

    double totalFixedWidth = 0;
    int flexCount = 0;
    for (final c in columns) {
      if (c.fixedWidth != null) {
        totalFixedWidth += c.fixedWidth!;
      } else {
        flexCount++;
      }
    }

    final remainingWidth = math.max(0.0, baseWidth - sideMargins - totalFixedWidth);
    final flexWidth = flexCount > 0 ? remainingWidth / flexCount : 0.0;

    final widths = List<double>.generate(columns.length, (i) {
      final column = columns[i];
      return (column.fixedWidth != null) ? column.fixedWidth! : flexWidth;
    });

    if (widths.length == 1) {
      widths[0] = math.max(0.0, widths[0] + sideMargins - checkBoxWidth);
    } else if (widths.length > 1) {
      widths[0] = math.max(0.0, widths[0] + leftMargin);
      widths[widths.length - 1] = math.max(0.0, widths[widths.length - 1] + margin);
    }

    return widths;
  }
}
