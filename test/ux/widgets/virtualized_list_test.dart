import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/virtualized/list.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('virtualized list renders visible items', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: WidgetsVirtualizedList(
              controller: controller,
              itemCount: 20,
              itemHeightBuilder: (_, __) => 50,
              itemBuilder: (_, index, __, ___) => Text('Item $index'),
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Item 0'), findsOneWidget);
    expect(find.text('Item 5'), findsWidgets);
  });

  testWidgets('virtualized list renders pager for wide layouts', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1500, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1200,
            height: 300,
            child: WidgetsVirtualizedList(
              controller: controller,
              itemCount: 20,
              itemHeightBuilder: (_, __) => 50,
              itemBuilder: (_, index, __, ___) => Text('Item $index'),
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);
    expect(find.byKey(const Key('smart-pager-top')), findsOneWidget);
  });
}
