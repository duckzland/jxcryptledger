import 'package:material_ui/material_ui.dart';
import '../../app/theme.dart';
import '../table/proxy.dart';
import '../table/row.dart';

class WidgetsVirtualizedTable<T> extends StatefulWidget {
  final ScrollController? vController;
  final ScrollController? hController;
  final List<T> data;
  final WidgetsTableRow Function(T row) rowBuilder;
  final int columnCount;
  final Widget Function(List<WidgetsTableRow> rows, ScrollController vController) childBuilder;

  final double headerHeight;
  final double rowHeight;
  final double topOffset;
  final double minHeight;
  final Color background;
  final Widget Function()? loaderBuilder;
  final double viewportMultiplier;

  final double? positionTop;
  final bool lateRefresh;

  const WidgetsVirtualizedTable({
    super.key,
    required this.data,
    required this.rowBuilder,
    required this.columnCount,
    required this.childBuilder,
    this.vController,
    this.hController,
    this.headerHeight = AppTheme.tableHeadingRowHeight,
    this.rowHeight = AppTheme.tableWidgetsTableRowMinHeight,
    this.topOffset = 78,
    this.minHeight = 126.0,
    this.background = AppTheme.panelBg,
    this.loaderBuilder,
    this.viewportMultiplier = 1.4,
    this.positionTop,
    this.lateRefresh = false,
  });

  @override
  State<WidgetsVirtualizedTable<T>> createState() => WidgetsVirtualizedTableState<T>();
}

class WidgetsVirtualizedTableState<T> extends State<WidgetsVirtualizedTable<T>> {
  int _rowStart = 0;
  int _rowEnd = 0;
  int _rowCount = -1;
  double _scrollPosition = 0.0;

  int get _viewportRows {
    final pos = vController.hasClients ? vController.position : null;
    final height = (pos != null && pos.hasViewportDimension) ? pos.viewportDimension : widget.rowHeight * widget.data.length.clamp(1, 40);
    return (height / widget.rowHeight).ceil().clamp(1, 200);
  }

  int get _targetBuildRows => (_viewportRows * widget.viewportMultiplier).ceil();

  int get _halfBuffer => ((_targetBuildRows - _viewportRows) / 2).ceil().clamp(2, 100);

  bool get shouldLateRefresh => widget.lateRefresh;

  late ScrollController vController;
  late ScrollController hController;

  @override
  void initState() {
    super.initState();

    vController = widget.vController ?? ScrollController();
    hController = widget.hController ?? ScrollController();
    vController.addListener(_refreshState);
    _updateVisibleRows();

    if (shouldLateRefresh) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refreshState());
    }
  }

  @override
  void didUpdateWidget(covariant WidgetsVirtualizedTable<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vController != widget.vController) {
      vController.removeListener(_refreshState);
      if (oldWidget.vController == null) {
        vController.dispose();
      }
      vController = widget.vController ?? ScrollController();
      vController.addListener(_refreshState);
    }

    if (oldWidget.hController != widget.hController) {
      if (oldWidget.hController == null) {
        hController.dispose();
      }
      hController = widget.hController ?? ScrollController();
    }

    _updateVisibleRows();

    if (shouldLateRefresh) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refreshState());
    }
  }

  @override
  void dispose() {
    vController.removeListener(_refreshState);

    if (widget.vController == null) {
      vController.dispose();
    }

    if (widget.hController == null) {
      hController.dispose();
    }

    super.dispose();
  }

  void _refreshState() {
    if (_updateVisibleRows() && mounted) setState(() {});
  }

  (int, int) computeRawRange(ScrollPosition pos) {
    if (!pos.hasPixels || !pos.hasViewportDimension) {
      return (0, 0);
    }

    double top = pos.pixels - (widget.headerHeight + 12.0);
    if (widget.positionTop != null) {
      top -= widget.positionTop!;
    }

    final rawStart = (top / widget.rowHeight).floor();
    final rawEnd = ((top + pos.viewportDimension) / widget.rowHeight).ceil();

    return (rawStart, rawEnd);
  }

  bool _updateVisibleRows() {
    final n = widget.data.length;
    if (n == 0) return false;

    if (n <= _targetBuildRows) {
      return _commitRange(0, n);
    }

    if (!vController.hasClients) return false;

    final pos = vController.position;
    final dy = pos.pixels - _scrollPosition;
    _scrollPosition = pos.pixels;

    final (rawStart, rawEnd) = computeRawRange(pos);
    if (rawEnd <= 0 || rawStart >= n) return false;

    final visStart = rawStart.clamp(0, n);
    final visEnd = rawEnd.clamp(visStart, n);
    final minBuf = (_halfBuffer * 0.75).ceil().clamp(2, _halfBuffer);

    final okTop = _rowStart == 0 || (visStart - _rowStart >= minBuf);
    final okBot = _rowEnd == n || (_rowEnd - visEnd >= minBuf);
    if (okTop && okBot && _rowEnd > _rowStart) return false;

    final jump = (dy.abs() / widget.rowHeight).ceil().clamp(0, _viewportRows);
    final lead = (_halfBuffer * 1.5).ceil() + jump;
    final trail = (_halfBuffer * 0.5).floor();

    var start = (visStart - (dy < 0 ? lead : trail)).clamp(0, n);
    var end = (visEnd + (dy > 0 ? lead : trail)).clamp(start, n);

    if (start <= _halfBuffer) start = 0;
    if (n - end <= _halfBuffer) end = n;

    return _commitRange(start, end);
  }

  bool _commitRange(int start, int end) {
    if (start == _rowStart && end == _rowEnd) return false;
    _rowStart = start;
    _rowEnd = end;
    return true;
  }

  List<WidgetsTableRow> _buildRows() {
    final countChanged = _rowCount != widget.data.length;
    _rowCount = widget.data.length;

    if (widget.data.isEmpty) {
      _rowStart = 0;
      _rowEnd = 0;
      return const <WidgetsTableRow>[];
    }

    if (widget.data.length <= _targetBuildRows) {
      _rowStart = 0;
      _rowEnd = widget.data.length;
      return widget.data.map(widget.rowBuilder).toList(growable: false);
    }

    if (!vController.hasClients) {
      return [
        WidgetsTableRow(
          key: const ValueKey('table_loader'),
          specificRowHeight: widget.data.length * widget.rowHeight,
          cells: [
            widget.loaderBuilder?.call() ??
                const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))),
            ...List.generate((widget.columnCount - 1).clamp(0, 50), (_) => const SizedBox.shrink()),
          ],
        ),
      ];
    }

    if (countChanged || _rowEnd <= _rowStart) {
      _rowStart = _rowStart.clamp(0, widget.data.length);
      _rowEnd = (_rowStart + _targetBuildRows).clamp(_rowStart, widget.data.length);
    }

    final start = _rowStart.clamp(0, widget.data.length);
    final end = _rowEnd.clamp(start, widget.data.length);
    final rows = <WidgetsTableRow>[];

    if (start > 0) {
      rows.add(_buildSpacerRow(start, 'top'));
    }
    for (var index = start; index < end; index++) {
      rows.add(widget.rowBuilder(widget.data[index]));
    }
    final remaining = widget.data.length - end;
    if (remaining > 0) {
      rows.add(_buildSpacerRow(remaining, 'bottom'));
    }

    return rows;
  }

  WidgetsTableRow _buildSpacerRow(int rowCount, String id) {
    return WidgetsTableRow(
      key: ValueKey('spacer_$id'),
      specificRowHeight: rowCount * widget.rowHeight,
      cells: List.generate(widget.columnCount, (_) => const SizedBox.shrink()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WidgetsTableProxy(
      vController: vController,
      hController: hController,
      headerHeight: widget.headerHeight,
      rowHeight: widget.rowHeight,
      topOffset: widget.topOffset,
      minHeight: widget.minHeight,
      background: widget.background,
      child: widget.childBuilder(_buildRows(), hController),
    );
  }
}
