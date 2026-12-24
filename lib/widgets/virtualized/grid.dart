import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'pager.dart';

class WidgetsVirtualizedGrid extends StatefulWidget {
  final ScrollController? controller;
  final int itemCount;
  final double minCrossAxisExtent;
  final int Function(double usableWidth)? columnCountBuilder;
  final double itemHeight;
  final double mainAxisSpacing;
  final double crossAxisSpacing;
  final EdgeInsets padding;
  final bool dragEnabled;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final Widget Function(int index, Widget child)? dragWidgetBuilder;
  final void Function(int oldIndex, int newIndex) onReorder;
  final bool pager;
  final double pagerX;
  final double pagerY;

  const WidgetsVirtualizedGrid({
    super.key,
    required this.itemCount,
    required this.itemHeight,
    required this.itemBuilder,
    required this.onReorder,
    this.controller,
    this.minCrossAxisExtent = 320.0,
    this.columnCountBuilder,
    this.mainAxisSpacing = 10.0,
    this.crossAxisSpacing = 10.0,
    this.padding = EdgeInsets.zero,
    this.dragEnabled = true,
    this.dragWidgetBuilder,
    this.pager = true,
    this.pagerX = -4,
    this.pagerY = 60,
  });

  @override
  State<WidgetsVirtualizedGrid> createState() => _WidgetsVirtualizedGridState();
}

class _WidgetsVirtualizedGridState extends State<WidgetsVirtualizedGrid> {
  late final ScrollController _scrollController = widget.controller ?? ScrollController();

  double _width = 0.0;
  double _height = 0.0;
  double _cellWidth = 0.0;
  double _totalHeight = 0.0;
  double _lastViewportDy = 0.0;

  String? _cachedKey;

  int _cols = 1;
  int? _dragStartIndex;
  int? _dragTargetIndex;

  Offset? _dragContentOffset;
  Offset _dragGrabDelta = Offset.zero;

  Timer? _autoScrollTimer;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _cachedKey = null;
      });
    });
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    if (widget.controller == null) {
      _scrollController.dispose();
    }
    super.dispose();
  }

  void _computeLayout(double width) {
    final ck = "$width-${widget.itemCount}-${widget.minCrossAxisExtent}-${widget.itemHeight}-${widget.pager}";
    if (_cachedKey == ck) return;
    _cachedKey = ck;

    final usableWidth = width.clamp(1.0, double.infinity);

    _cols = widget.columnCountBuilder != null
        ? widget.columnCountBuilder!(usableWidth).clamp(1, 100)
        : ((usableWidth + widget.crossAxisSpacing) / (widget.minCrossAxisExtent + widget.crossAxisSpacing)).floor().clamp(1, 100);

    _cellWidth = _cols == 1 ? usableWidth : (usableWidth - (_cols - 1) * widget.crossAxisSpacing) / _cols;

    final rowCount = (widget.itemCount / _cols).ceil();

    _totalHeight =
        widget.padding.top +
        widget.padding.bottom +
        (rowCount == 0 ? 0.0 : rowCount * widget.itemHeight + (rowCount - 1) * widget.mainAxisSpacing);
  }

  Rect _rectForVisualSlot(int visualIndex) {
    final row = visualIndex ~/ _cols;
    final col = visualIndex % _cols;
    final left = col * (_cellWidth + widget.crossAxisSpacing);
    final top = widget.padding.top + row * (widget.itemHeight + widget.mainAxisSpacing);
    return Rect.fromLTWH(left, top, _cellWidth, widget.itemHeight);
  }

  int _visualSlotForDataIndex(int dataIndex) {
    if (_dragStartIndex == null || _dragTargetIndex == null) return dataIndex;
    if (dataIndex == _dragStartIndex) return _dragTargetIndex!;

    if (_dragStartIndex! < _dragTargetIndex!) {
      if (dataIndex > _dragStartIndex! && dataIndex <= _dragTargetIndex!) {
        return dataIndex - 1;
      }
    } else if (_dragStartIndex! > _dragTargetIndex!) {
      if (dataIndex >= _dragTargetIndex! && dataIndex < _dragStartIndex!) {
        return dataIndex + 1;
      }
    }
    return dataIndex;
  }

  int _hitTestSlot(Offset contentPos) {
    if (widget.itemCount == 0) return 0;

    final cardLeft = contentPos.dx - _dragGrabDelta.dx;
    final cardTop = contentPos.dy - _dragGrabDelta.dy;
    final centerX = (cardLeft + _cellWidth / 2).clamp(0.0, _width);
    final centerY = (cardTop + widget.itemHeight / 2 - widget.padding.top).clamp(0.0, _totalHeight);

    final col = (centerX / (_cellWidth + widget.crossAxisSpacing)).floor().clamp(0, _cols - 1);
    final maxRow = ((widget.itemCount - 1) ~/ _cols).clamp(0, 999999);
    final row = (centerY / (widget.itemHeight + widget.mainAxisSpacing)).floor().clamp(0, maxRow);

    return (row * _cols + col).clamp(0, widget.itemCount - 1);
  }

  void _startDrag(int dataIndex, Offset globalPos) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;

    final localViewport = box.globalToLocal(globalPos);
    final scrollPx = _scrollController.hasClients ? _scrollController.offset : 0.0;
    final contentPos = Offset(localViewport.dx, localViewport.dy + scrollPx);
    final itemRect = _rectForVisualSlot(dataIndex);

    setState(() {
      _dragStartIndex = dataIndex;
      _dragTargetIndex = dataIndex;
      _dragContentOffset = contentPos;
      _dragGrabDelta = contentPos - itemRect.topLeft;
      _lastViewportDy = localViewport.dy;
    });

    _startAutoScrollLoop();
  }

  void _updateDrag(Offset globalPos) {
    if (_dragStartIndex == null) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;

    final localViewport = box.globalToLocal(globalPos);
    _lastViewportDy = localViewport.dy;
    _recalculateHover(localViewport.dx, localViewport.dy);
  }

  void _recalculateHover(double viewportDx, double viewportDy) {
    if (_dragStartIndex == null) return;
    final scrollPx = _scrollController.hasClients ? _scrollController.offset : 0.0;
    final contentPos = Offset(viewportDx, viewportDy + scrollPx);
    final hovered = _hitTestSlot(contentPos);

    setState(() {
      _dragContentOffset = contentPos;
      _dragTargetIndex = hovered;
    });
  }

  void _endDrag() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;

    final oldIdx = _dragStartIndex;
    final newIdx = _dragTargetIndex;

    setState(() {
      _dragStartIndex = null;
      _dragTargetIndex = null;
      _dragContentOffset = null;
    });

    if (oldIdx != null && newIdx != null && oldIdx != newIdx) {
      widget.onReorder(oldIdx, newIdx);
    }
  }

  void _startAutoScrollLoop() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (_dragStartIndex == null || !_scrollController.hasClients) return;

      final edgeZone = (_height * 0.25).clamp(16.0, 56.0);
      const maxSpeed = 14.0;
      double delta = 0.0;

      if (_lastViewportDy < edgeZone) {
        delta = -maxSpeed * (1.0 - (_lastViewportDy / edgeZone).clamp(0.0, 1.0));
      } else if (_lastViewportDy > _height - edgeZone) {
        final dist = (_height - _lastViewportDy).clamp(0.0, edgeZone);
        delta = maxSpeed * (1.0 - dist / edgeZone);
      }

      if (delta != 0.0) {
        final pos = _scrollController.position;
        final next = (pos.pixels + delta).clamp(0.0, pos.maxScrollExtent);
        if (next != pos.pixels) {
          _scrollController.jumpTo(next);
          _recalculateHover(_dragContentOffset?.dx ?? 0.0, _lastViewportDy);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth;
        _height = constraints.maxHeight;
        _computeLayout(_width);

        final maxScroll = (_totalHeight - _height).clamp(0.0, double.infinity);

        if (_scrollController.hasClients) {
          final offset = _scrollController.position;
          offset.applyViewportDimension(_height);
          offset.applyContentDimensions(0.0, maxScroll);
          if (offset.hasPixels && offset.pixels > maxScroll) {
            offset.correctBy(maxScroll - offset.pixels);
            offset.notifyListeners();
          }
        }

        return ListenableBuilder(
          listenable: _scrollController,
          builder: (context, _) {
            final scrollPx = _scrollController.hasClients ? _scrollController.offset : 0.0;

            final rowStep = widget.itemHeight + widget.mainAxisSpacing;
            final firstRow = ((scrollPx - widget.padding.top) / rowStep).floor().clamp(0, 999999);
            final lastRow = ((scrollPx + _height - widget.padding.top) / rowStep).ceil().clamp(0, 999999);

            final startIdx = (firstRow * _cols).clamp(0, widget.itemCount);
            final endIdx = ((lastRow + 1) * _cols).clamp(0, widget.itemCount);

            final indicesToRender = <int>{for (int i = startIdx; i < endIdx; i++) i, ?_dragStartIndex}.toList();

            if (_dragStartIndex != null) {
              indicesToRender.remove(_dragStartIndex);
              indicesToRender.add(_dragStartIndex!);
            }

            final children = <Widget>[];
            for (final dataIndex in indicesToRender) {
              final isDragged = dataIndex == _dragStartIndex;
              final child = _buildInteractiveCell(context, dataIndex);

              final Offset targetTopLeft;
              if (isDragged && _dragContentOffset != null) {
                targetTopLeft = _dragContentOffset! - _dragGrabDelta;
              } else {
                final slot = _visualSlotForDataIndex(dataIndex);
                targetTopLeft = _rectForVisualSlot(slot).topLeft;
              }

              children.add(
                AnimatedPositioned(
                  key: ValueKey('grid_item_$dataIndex'),
                  duration: (!isDragged && _dragStartIndex != null) ? const Duration(milliseconds: 180) : Duration.zero,
                  curve: Curves.easeOutCubic,
                  left: targetTopLeft.dx,
                  top: targetTopLeft.dy,
                  width: _cellWidth,
                  height: widget.itemHeight,
                  child: isDragged ? (widget.dragWidgetBuilder?.call(dataIndex, child) ?? child) : child,
                ),
              );
            }

            return MouseRegion(
              cursor: _dragStartIndex != null ? SystemMouseCursors.move : MouseCursor.defer,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  SingleChildScrollView(
                    controller: _scrollController,
                    physics: _dragStartIndex != null ? const NeverScrollableScrollPhysics() : null,
                    child: SizedBox(
                      height: _totalHeight,
                      child: Stack(clipBehavior: Clip.none, children: children),
                    ),
                  ),
                  if (_width > 1000 && widget.pager)
                    Positioned(
                      left: widget.pagerX,
                      bottom: widget.pagerY,
                      child: WidgetsVirtualizedPager(
                        controller: _scrollController,
                        sameHeight: true,
                        rowCount: (widget.itemCount / _cols).ceil(),
                        topPadding: widget.padding.top,
                        heights: [widget.itemHeight + widget.mainAxisSpacing],
                        offset: scrollPx,
                        maxScroll: maxScroll,
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildInteractiveCell(BuildContext context, int dataIndex) {
    final content = widget.itemBuilder(context, dataIndex);
    if (!widget.dragEnabled) return content;

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(child: content),
        MouseRegion(
          opaque: true,
          cursor: SystemMouseCursors.move,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) {
              if (event.kind == PointerDeviceKind.mouse && event.buttons != kPrimaryButton) {
                return;
              }
              _startDrag(dataIndex, event.position);
            },
            onPointerMove: (event) {
              if (_dragStartIndex == dataIndex) {
                _updateDrag(event.position);
              }
            },
            onPointerUp: (event) {
              if (_dragStartIndex == dataIndex) {
                _endDrag();
              }
            },
            onPointerCancel: (event) {
              if (_dragStartIndex == dataIndex) {
                _endDrag();
              }
            },
            child: const ColoredBox(color: Colors.transparent),
          ),
        ),
      ],
    );
  }
}
