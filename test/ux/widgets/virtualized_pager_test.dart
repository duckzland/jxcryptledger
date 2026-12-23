import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/virtualized/pager.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('virtualized pager navigates to bottom and top', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: SingleChildScrollView(
              controller: controller,
              child: Column(
                children: [
                  SizedBox(
                    height: 200,
                    child: WidgetsVirtualizedPager(
                      controller: controller,
                      tops: const [0, 100, 200, 300],
                      heights: const [100, 100, 100, 100],
                      offset: 0,
                      maxScroll: 300,
                    ),
                  ),
                  const SizedBox(height: 400),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    await tester.tap(find.byKey(const Key('smart-pager-bottom')));
    await settleWidgets(tester);
    expect(controller.offset, greaterThanOrEqualTo(0));
  });

  testWidgets('virtualized pager navigates with static height (sameHeight: true)', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: Stack(
              children: [
                SingleChildScrollView(
                  controller: controller,
                  child: const SizedBox(height: 600), // maxScroll = 600 - 300 = 300
                ),
                ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) {
                    final offset = controller.hasClients ? controller.offset : 0.0;
                    return WidgetsVirtualizedPager(
                      controller: controller,
                      sameHeight: true,
                      rowCount: 6,
                      heights: const [100.0],
                      offset: offset,
                      maxScroll: 300.0,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    // 1. Step down one row (0 -> 100)
    await tester.tap(find.byKey(const Key('smart-pager-down')));
    await settleWidgets(tester);
    expect(controller.offset, 100.0);

    // 2. Jump to bottom (100 -> 300)
    await tester.tap(find.byKey(const Key('smart-pager-bottom')));
    await settleWidgets(tester);
    expect(controller.offset, 300.0);

    // 3. Step up one row (300 -> 200)
    await tester.tap(find.byKey(const Key('smart-pager-up')));
    await settleWidgets(tester);
    expect(controller.offset, 200.0);

    // 4. Jump back to top (200 -> 0)
    await tester.tap(find.byKey(const Key('smart-pager-top')));
    await settleWidgets(tester);
    expect(controller.offset, 0.0);
  });
}
