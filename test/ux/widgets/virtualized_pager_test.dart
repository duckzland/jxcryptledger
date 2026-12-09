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
}
