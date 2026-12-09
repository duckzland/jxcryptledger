import 'package:material_ui/material_ui.dart';

import '../buttons/action.dart';
import '../panel.dart';

class WidgetsVirtualizedPager extends StatelessWidget {
  final ScrollController controller;
  final List<double> tops;
  final List<double> heights;
  final double offset;
  final double maxScroll;

  const WidgetsVirtualizedPager({
    super.key,
    required this.controller,
    required this.tops,
    required this.heights,
    required this.offset,
    required this.maxScroll,
  });

  void _scrollBy(int delta) {
    int current = tops.length - 1;

    for (int i = 0; i < tops.length - 1; i++) {
      if (offset >= tops[i] - 1.0 && offset < tops[i + 1] - 1.0) {
        current = i;
        break;
      }
    }

    final targetIndex = (current + delta).clamp(0, tops.length - 1);
    controller.jumpTo(tops[targetIndex].clamp(0.0, maxScroll));
  }

  @override
  Widget build(BuildContext context) {
    if (tops.length <= 1 || maxScroll <= 1.0) {
      return const SizedBox.shrink();
    }

    final isAtTop = offset <= 1.0;
    final isAtBottom = offset >= maxScroll - 1.0;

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
            onPressed: (_) => controller.jumpTo(0.0),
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
            onPressed: (_) => _scrollBy(-1),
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
            onPressed: (_) => _scrollBy(1),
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
            onPressed: (_) => controller.jumpTo(maxScroll),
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
