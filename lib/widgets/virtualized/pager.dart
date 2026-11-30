import 'package:flutter/material.dart';

import '../buttons/action.dart';
import '../panel.dart';

class WidgetsVirtualizedPager extends StatefulWidget {
  final ScrollController controller;
  final List<double> tops;
  final List<double> heights;
  final double separatorHeight;

  const WidgetsVirtualizedPager({
    super.key,
    required this.controller,
    required this.tops,
    required this.heights,
    this.separatorHeight = 0.0,
  });

  @override
  State<WidgetsVirtualizedPager> createState() => _WidgetsVirtualizedPagerState();
}

class _WidgetsVirtualizedPagerState extends State<WidgetsVirtualizedPager> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant WidgetsVirtualizedPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (mounted) setState(() {});
  }

  int _getCurrentPanelIndex(double scrollPx) {
    final probe = scrollPx + 20.0;
    for (int i = 0; i < widget.tops.length; i++) {
      if (probe < widget.tops[i] + widget.heights[i] + widget.separatorHeight) {
        return i;
      }
    }
    return widget.tops.length - 1;
  }

  void _scrollToIndex(int index) {
    if (!widget.controller.hasClients || !widget.controller.position.hasContentDimensions) return;

    final maxScroll = widget.controller.position.maxScrollExtent;
    final target = index >= widget.tops.length - 1 ? maxScroll : widget.tops[index.clamp(0, widget.tops.length - 1)].clamp(0.0, maxScroll);
    widget.controller.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.controller.hasClients || !widget.controller.position.hasContentDimensions || widget.tops.length <= 1) {
      return const SizedBox.shrink();
    }

    final offset = widget.controller.offset;
    final maxScroll = widget.controller.position.maxScrollExtent;
    if (maxScroll <= 1.0) return const SizedBox.shrink();

    final current = _getCurrentPanelIndex(offset);
    final isAtTop = offset <= 1.0;
    final isAtBottom = offset >= maxScroll - 1.0 || current >= widget.tops.length - 1;
    final isPartiallyScrolled = (offset - widget.tops[current]).abs() > 24.0;

    const btnSize = Size(32, 36);
    const iconSize = 13.0;
    const paddingSize = EdgeInsets.zero;

    return WidgetsPanel(
      padding: EdgeInsets.zero,
      borderRadius: 12.0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 0.0,
        children: [
          WidgetsButtonsAction(
            key: const Key("smart-pager-top"),
            icon: Icons.keyboard_double_arrow_up,
            padding: paddingSize,
            iconSize: iconSize,
            minimumSize: btnSize,
            onPressed: (_) => _scrollToIndex(0),
            ghostMode: true,
            filledMode: false,
            radius: 0.0,
            evaluator: (s) => isAtTop ? s.disable() : s.normal(),
          ),
          WidgetsButtonsAction(
            key: const Key("smart-pager-up"),
            icon: Icons.keyboard_arrow_up,
            padding: paddingSize,
            iconSize: iconSize,
            minimumSize: btnSize,
            onPressed: (_) => _scrollToIndex(isPartiallyScrolled ? current : current - 1),
            ghostMode: true,
            filledMode: false,
            radius: 0.0,
            evaluator: (s) => isAtTop ? s.disable() : s.normal(),
          ),
          WidgetsButtonsAction(
            key: const Key("smart-pager-down"),
            icon: Icons.keyboard_arrow_down,
            padding: paddingSize,
            iconSize: iconSize,
            minimumSize: btnSize,
            onPressed: (_) => _scrollToIndex(current + 1),
            ghostMode: true,
            filledMode: false,
            radius: 0.0,
            evaluator: (s) => isAtBottom ? s.disable() : s.normal(),
          ),
          WidgetsButtonsAction(
            key: const Key("smart-pager-bottom"),
            icon: Icons.keyboard_double_arrow_down,
            padding: paddingSize,
            iconSize: iconSize,
            minimumSize: btnSize,
            onPressed: (_) => _scrollToIndex(widget.tops.length),
            ghostMode: true,
            filledMode: false,
            radius: 0.0,
            evaluator: (s) => isAtBottom ? s.disable() : s.normal(),
          ),
        ],
      ),
    );
  }
}
