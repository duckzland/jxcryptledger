import 'package:material_ui/material_ui.dart';

import 'pager.dart';

class WidgetsVirtualizedList extends StatefulWidget {
  final ScrollController controller;
  final int itemCount;
  final double separatorHeight;
  final double Function(int index, double crossAxisExtent)? itemHeightBuilder;
  final Widget Function(BuildContext context, int index, double itemTop, double itemHeight) itemBuilder;
  final bool pager;
  final double pagerX;
  final double pagerY;
  final bool sameHeight;
  final List<double> pagerHeights;

  const WidgetsVirtualizedList({
    super.key,
    required this.controller,
    required this.itemCount,
    this.itemHeightBuilder,
    required this.itemBuilder,
    this.separatorHeight = 0.0,
    this.pager = true,
    this.pagerX = -4,
    this.pagerY = 60,
    this.sameHeight = false,
    this.pagerHeights = const [],
  }) : assert(
         sameHeight ? pagerHeights.length > 0 : itemHeightBuilder != null,
         'Provide pagerHeights when sameHeight is true, or itemHeightBuilder when sameHeight is false.',
       );

  @override
  State<WidgetsVirtualizedList> createState() => _WidgetsVirtualizedListState();
}

class _WidgetsVirtualizedListState extends State<WidgetsVirtualizedList> {
  double _width = 0.0;
  double _height = 0.0;
  List<double> _tops = const [];
  List<double> _heights = const [];
  double _totalHeight = 0.0;
  String? _cachedKey;

  double get _uniformItemHeight => widget.pagerHeights.isNotEmpty ? widget.pagerHeights.first : 0.0;

  double get _uniformStep => _uniformItemHeight + widget.separatorHeight;

  @override
  void initState() {
    super.initState();

    _ensureLayout(_width, _height);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _cachedKey = null;
        _ensureLayout(_width, _height);
      });
    });
  }

  @override
  void didUpdateWidget(covariant WidgetsVirtualizedList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _cachedKey = null;
    _ensureLayout(_width, _height);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _cachedKey = null;
        _ensureLayout(_width, _height);
      });
    });
  }

  void _ensureLayout(double width, double height) {
    final ck = "$width-$height-${widget.itemCount}-${widget.sameHeight}-$_uniformItemHeight";

    if (_cachedKey == ck) return;

    _cachedKey = ck;

    if (widget.sameHeight) {
      _tops = const [];
      _heights = const [];
      _totalHeight = widget.itemCount == 0 ? 0.0 : widget.itemCount * _uniformStep;
      return;
    }

    _totalHeight = 0.0;
    _tops = List<double>.filled(widget.itemCount, 0.0);
    _heights = List<double>.filled(widget.itemCount, 0.0);

    for (int i = 0; i < widget.itemCount; i++) {
      final h = widget.itemHeightBuilder!(i, width);
      _tops[i] = _totalHeight;
      _heights[i] = h;
      if (h != 0.0) {
        _totalHeight += h + widget.separatorHeight;
      }
    }
  }

  int _firstVisibleIndex(double scrollPx) {
    if (widget.sameHeight) {
      if (_uniformStep <= 0.0) return 0;
      return (scrollPx / _uniformStep).floor().clamp(0, widget.itemCount);
    }

    int low = 0;
    int high = _tops.length - 1;
    int result = _tops.length;

    while (low <= high) {
      final mid = (low + high) >> 1;
      if (_tops[mid] + _heights[mid] >= scrollPx) {
        result = mid;
        high = mid - 1;
      } else {
        low = mid + 1;
      }
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth;
        _height = constraints.maxHeight;

        _ensureLayout(_width, _height);

        final maxScroll = (_totalHeight - _height).clamp(0.0, double.infinity);

        if (widget.controller.hasClients) {
          final offset = widget.controller.position;

          offset.applyViewportDimension(_height);
          offset.applyContentDimensions(0.0, maxScroll);

          if (offset.hasPixels && offset.pixels > maxScroll) {
            offset.correctBy(maxScroll - offset.pixels);
            offset.notifyListeners();
          }
        }

        return ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final scrollPx = widget.controller.hasClients ? widget.controller.offset : 0.0;
            final start = _firstVisibleIndex(scrollPx);
            final children = <Widget>[];

            if (widget.sameHeight) {
              final itemH = _uniformItemHeight;
              final step = _uniformStep;
              for (int i = start; i < widget.itemCount; i++) {
                final top = i * step;
                if (top > scrollPx + _height) break;
                children.add(Positioned(top: top, left: 2, right: 2, height: step, child: widget.itemBuilder(context, i, top, itemH)));
              }
            } else {
              for (int i = start; i < _tops.length && _tops[i] <= scrollPx + _height; i++) {
                children.add(
                  Positioned(
                    top: _tops[i],
                    left: 2,
                    right: 2,
                    height: _heights[i] + widget.separatorHeight,
                    child: widget.itemBuilder(context, i, _tops[i], _heights[i]),
                  ),
                );
              }
            }

            return Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                SingleChildScrollView(
                  controller: widget.controller,
                  child: SizedBox(
                    height: _totalHeight,
                    child: Stack(children: children),
                  ),
                ),
                if (_width > 1000 && widget.pager)
                  Positioned(
                    left: widget.pagerX,
                    bottom: widget.pagerY,
                    child: WidgetsVirtualizedPager(
                      controller: widget.controller,
                      sameHeight: widget.sameHeight,
                      rowCount: widget.itemCount,
                      tops: _tops,
                      heights: widget.sameHeight ? [_uniformStep] : _heights,
                      offset: scrollPx,
                      maxScroll: maxScroll,
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
