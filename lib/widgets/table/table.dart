import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'column.dart';
import 'row.dart';

class WidgetsTable extends StatelessWidget {
  const WidgetsTable({
    super.key,
    required this.columns,
    required this.rows,
    this.footers = const <DataRow>[],
    this.sortColumnIndex,
    this.sortAscending = true,
    this.onSelectAll,
    this.isAllSelected,
    this.showCheckbox = true,
    this.showHeader = true,
    this.showFooter = true,
    this.headingRowHeight = AppTheme.tableHeadingRowHeight,
    this.rowHeight = AppTheme.tableDataRowMinHeight,
    this.minWidth,
    this.scrollController,
    this.horizontalScrollController,
    this.isVerticalScrollBarVisible,
    this.isHorizontalScrollBarVisible,
    this.empty,
    this.border,
  });

  final List<DataColumn> columns;
  final List<DataRow> rows;
  final List<DataRow> footers;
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
  final ScrollController? scrollController;
  final ScrollController? horizontalScrollController;
  final bool? isVerticalScrollBarVisible;
  final bool? isHorizontalScrollBarVisible;
  final Widget? empty;
  final TableBorder? border;

  static const _headingRowKey = ValueKey('heading_row');
  static const _rowBorder = Border(
    top: BorderSide(color: AppTheme.divider, width: AppTheme.tableDividerThickness),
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

  Widget _buildCheckbox({required bool? checked, required ValueChanged<bool?>? onTap, required bool tristate, required double height}) {
    return Container(
      alignment: Alignment.center,
      constraints: BoxConstraints(minHeight: height, maxHeight: height),
      padding: EdgeInsetsDirectional.only(start: AppTheme.tableHorizontalMargin, end: AppTheme.tableHorizontalMargin / 2.0),
      child: Checkbox(value: checked, onChanged: onTap, tristate: tristate),
    );
  }

  Widget _buildHeadingCell({
    required EdgeInsetsGeometry padding,
    required Widget label,
    required VoidCallback? onSort,
    required bool sorted,
    required bool ascending,
  }) {
    return InkWell(
      onTap: onSort,
      child: Container(
        padding: padding,
        height: headingRowHeight,
        alignment: AlignmentDirectional.centerStart,
        child: DefaultTextStyle(
          style: AppTheme.tableHeadingTextStyle,
          softWrap: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            spacing: 2,
            children: [
              Flexible(child: label),
              if (onSort != null && sorted) ...[Icon(ascending ? Icons.arrow_upward : Icons.arrow_downward, size: 16.0)],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooterCell({required EdgeInsetsGeometry padding, required Widget label}) {
    return Container(
      padding: padding,
      height: headingRowHeight,
      alignment: AlignmentDirectional.centerStart,
      child: DefaultTextStyle(style: AppTheme.tableHeadingTextStyle, softWrap: false, child: label),
    );
  }

  Widget _buildDataCell({
    required EdgeInsetsGeometry padding,
    required double? height,
    required Widget label,
    required GestureTapCallback? onTap,
    required VoidCallback? onSelect,
    required WidgetStateProperty<Color?>? color,
  }) {
    final h = height ?? rowHeight;
    Widget c = Container(
      padding: padding,
      constraints: BoxConstraints(minHeight: h, maxHeight: h),
      alignment: AlignmentDirectional.centerStart,
      child: DefaultTextStyle(style: AppTheme.tableDataTextStyle, child: label),
    );

    if (onSelect != null || onTap != null) {
      c = TableRowInkWell(onTap: onTap ?? onSelect, overlayColor: color, child: c);
    }

    return c;
  }

  TableRow _buildHeaderRow(List<EdgeInsetsDirectional> padding) {
    return TableRow(
      key: _headingRowKey,
      decoration: BoxDecoration(
        border: const Border(
          bottom: BorderSide(color: AppTheme.divider, width: AppTheme.tableDividerThickness),
        ),
        color: AppTheme.tableHeaderBg,
      ),
      children: [
        if (showCheckbox)
          _buildCheckbox(
            checked: _headingChecked,
            onTap: (checked) => onSelectAll?.call(checked),
            tristate: true,
            height: headingRowHeight,
          ),
        for (int i = 0; i < columns.length; i++)
          _buildHeadingCell(
            padding: padding[i],
            label: columns[i].label,
            onSort: () => columns[i].onSort?.call(i, sortColumnIndex != i || !sortAscending),
            sorted: i == sortColumnIndex,
            ascending: sortAscending,
          ),
      ],
    );
  }

  List<TableRow> _buildContentRow(List<EdgeInsetsDirectional> padding) {
    return List<TableRow>.generate(rows.length, (n) {
      final row = rows[n] as WidgetsTableRow;

      return TableRow(
        key: row.key,
        decoration: BoxDecoration(border: _rowBorder, color: row.selected ? AppTheme.primary.withValues(alpha: 0.08) : AppTheme.tableRowBg),
        children: [
          if (showCheckbox)
            _buildCheckbox(checked: row.selected, onTap: row.onSelectChanged, tristate: false, height: row.specificRowHeight ?? rowHeight),

          for (int i = 0; i < columns.length; i++)
            _buildDataCell(
              padding: padding[i],
              height: row.specificRowHeight,
              label: row.cells[i].child,
              onTap: row.onTap,
              onSelect: () => row.onSelectChanged?.call(!row.selected),
              color: row.color,
            ),
        ],
      );
    });
  }

  List<TableRow> _buildFooterRow(List<EdgeInsetsDirectional> padding) {
    return List<TableRow>.generate(footers.length, (n) {
      final footer = footers[n];

      return TableRow(
        decoration: const BoxDecoration(border: _rowBorder, color: AppTheme.tableHeaderBg),
        children: [
          if (showCheckbox) SizedBox(height: headingRowHeight),
          for (int i = 0; i < columns.length; i++) _buildFooterCell(padding: padding[i], label: footer.cells[i].child),
        ],
      );
    });
  }

  List<double> _calculateDataColumnSizes(BoxConstraints constraints, double checkBoxWidth) {
    const margin = AppTheme.tableHorizontalMargin;
    final baseWidth = minWidth != null && constraints.maxWidth < minWidth! ? minWidth! : constraints.maxWidth;
    final leftMargin = checkBoxWidth > 0 ? margin / 2 : margin;
    final sideMargins = checkBoxWidth + leftMargin + margin;

    double totalFixedWidth = 0;
    int flexCount = 0;
    for (final c in columns) {
      if (c is WidgetsTableColumn && c.fixedWidth != null) {
        totalFixedWidth += c.fixedWidth!;
      } else {
        flexCount++;
      }
    }

    final remainingWidth = math.max(0.0, baseWidth - sideMargins - totalFixedWidth);
    final flexWidth = flexCount > 0 ? remainingWidth / flexCount : 0.0;

    final widths = List<double>.generate(columns.length, (i) {
      final column = columns[i];
      return (column is WidgetsTableColumn && column.fixedWidth != null) ? column.fixedWidth! : flexWidth;
    });

    if (widths.length == 1) {
      widths[0] = math.max(0.0, widths[0] + sideMargins - checkBoxWidth);
    } else if (widths.length > 1) {
      widths[0] = math.max(0.0, widths[0] + leftMargin);
      widths[widths.length - 1] = math.max(0.0, widths[widths.length - 1] + margin);
    }

    return widths;
  }

  @override
  Widget build(BuildContext context) {
    final checkBoxWidth = showCheckbox ? AppTheme.tableHorizontalMargin + Checkbox.width + AppTheme.tableHorizontalMargin / 2.0 : 0.0;
    final padding = List<EdgeInsetsDirectional>.generate(columns.length, (i) {
      return EdgeInsetsDirectional.only(
        start: i == 0
            ? (showCheckbox ? AppTheme.tableHorizontalMargin / 2.0 : AppTheme.tableHorizontalMargin)
            : AppTheme.tableColumnSpacing / 2.0,
        end: i == columns.length - 1 ? AppTheme.tableHorizontalMargin : AppTheme.tableColumnSpacing / 2.0,
      );
    });

    return LayoutBuilder(
      builder: (context, constraints) {
        final widths = _calculateDataColumnSizes(constraints, checkBoxWidth);

        final widthsAsMap = <int, TableColumnWidth>{
          if (showCheckbox) 0: FixedColumnWidth(checkBoxWidth),
          for (int i = 0; i < widths.length; i++) i + (showCheckbox ? 1 : 0): FixedColumnWidth(widths[i]),
        };

        final totalWidth = checkBoxWidth + widths.fold<double>(0.0, (sum, w) => sum + w);

        final header = showHeader
            ? Table(columnWidths: widthsAsMap, border: border, children: [_buildHeaderRow(padding)])
            : const SizedBox.shrink();

        final content = (rows.isEmpty)
            ? Flexible(fit: FlexFit.tight, child: empty ?? const SizedBox())
            : Flexible(
                fit: FlexFit.tight,
                child: SingleChildScrollView(
                  controller: scrollController,
                  scrollDirection: Axis.vertical,
                  child: Table(
                    columnWidths: widthsAsMap,
                    children: _buildContentRow(padding),
                    border: border != null
                        ? TableBorder(
                            left: border!.left,
                            right: border!.right,
                            bottom: border!.bottom,
                            verticalInside: border!.verticalInside,
                            horizontalInside: border!.horizontalInside,
                            borderRadius: border!.borderRadius,
                          )
                        : null,
                  ),
                ),
              );

        final footer = (showFooter && footers.isNotEmpty)
            ? Table(columnWidths: widthsAsMap, border: border, children: _buildFooterRow(padding))
            : const SizedBox.shrink();

        return Material(
          type: MaterialType.transparency,
          borderRadius: border?.borderRadius,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: SingleChildScrollView(
              controller: horizontalScrollController,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: totalWidth,
                child: Column(mainAxisSize: MainAxisSize.min, children: [header, content, footer]),
              ),
            ),
          ),
        );
      },
    );
  }
}
