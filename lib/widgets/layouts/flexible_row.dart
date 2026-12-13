import 'package:material_ui/material_ui.dart';

typedef WidgetsLayoutFlexibleRowSlotBuilder = List<Widget> Function(bool isNarrow, BoxConstraints constraints);

class WidgetsLayoutFlexibleRow extends StatelessWidget {
  final WidgetsLayoutFlexibleRowSlotBuilder? left;
  final WidgetsLayoutFlexibleRowSlotBuilder? middle;
  final WidgetsLayoutFlexibleRowSlotBuilder? right;
  final double breakpoint;

  final bool centerOnNarrowLeft;
  final bool centerOnNarrowMiddle;
  final bool centerOnNarrowRight;

  final bool stackOnNarrowLeft;
  final bool stackOnNarrowMiddle;
  final bool stackOnNarrowRight;

  const WidgetsLayoutFlexibleRow({
    super.key,
    this.left,
    this.middle,
    this.right,
    this.breakpoint = 560,
    this.centerOnNarrowLeft = false,
    this.centerOnNarrowMiddle = false,
    this.centerOnNarrowRight = false,
    this.stackOnNarrowLeft = false,
    this.stackOnNarrowMiddle = true,
    this.stackOnNarrowRight = false,
  });

  @override
  Widget build(BuildContext context) {
    final noScrollbar = ScrollConfiguration.of(context).copyWith(scrollbars: false);

    Widget buildFlowRow(List<Widget> items, {bool center = false}) {
      final scroll = ScrollConfiguration(
        behavior: noScrollbar,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: items),
        ),
      );

      return center ? Center(child: scroll) : scroll;
    }

    Widget buildMiddleFlow(List<Widget> items, double minWidth, {bool center = false}) {
      return SizedBox(
        height: 38,
        child: CustomScrollView(
          scrollDirection: Axis.horizontal,
          scrollBehavior: noScrollbar,
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: minWidth),
                child: Row(
                  mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.spaceEvenly,
                  spacing: 16,
                  children: items,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final isNarrow = maxWidth <= breakpoint;

        final leftItems = left?.call(isNarrow, constraints) ?? const [];
        final middleItems = middle?.call(isNarrow, constraints) ?? const [];
        final rightItems = right?.call(isNarrow, constraints) ?? const [];

        if (!isNarrow) {
          return Row(
            spacing: 20,
            children: [
              if (leftItems.isNotEmpty) buildFlowRow(leftItems),
              if (middleItems.isNotEmpty) Expanded(child: buildMiddleFlow(middleItems, 0)),
              if (rightItems.isNotEmpty) buildFlowRow(rightItems),
            ],
          );
        }

        final inlineSlots = <Widget>[
          if (leftItems.isNotEmpty && !stackOnNarrowLeft) buildFlowRow(leftItems, center: centerOnNarrowLeft),
          if (middleItems.isNotEmpty && !stackOnNarrowMiddle)
            Expanded(child: buildMiddleFlow(middleItems, 0, center: centerOnNarrowMiddle)),
          if (rightItems.isNotEmpty && !stackOnNarrowRight) buildFlowRow(rightItems, center: centerOnNarrowRight),
        ];

        return Column(
          spacing: 10,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (inlineSlots.isNotEmpty)
              inlineSlots.any((w) => w is Expanded)
                  ? Row(spacing: 16, children: inlineSlots)
                  : SizedBox(
                      height: 42,
                      child: CustomScrollView(
                        scrollDirection: Axis.horizontal,
                        scrollBehavior: noScrollbar,
                        slivers: [
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minWidth: maxWidth),
                              child: Row(
                                mainAxisAlignment: inlineSlots.length == 1 ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                spacing: 20,
                                children: inlineSlots,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            if (leftItems.isNotEmpty && stackOnNarrowLeft) buildFlowRow(leftItems, center: centerOnNarrowLeft),
            if (rightItems.isNotEmpty && stackOnNarrowRight) buildFlowRow(rightItems, center: centerOnNarrowRight),
            if (middleItems.isNotEmpty && stackOnNarrowMiddle) buildMiddleFlow(middleItems, maxWidth, center: centerOnNarrowMiddle),
          ],
        );
      },
    );
  }
}
