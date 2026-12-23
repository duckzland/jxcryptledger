import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/virtualized/grid.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('virtualized grid renders visible cells flush to edges', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 610, // 2 columns of 300px + 10px spacing
            height: 300,
            child: WidgetsVirtualizedGrid(
              controller: controller,
              itemCount: 20,
              minCrossAxisExtent: 300,
              itemHeight: 100,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              itemBuilder: (_, index) => SizedBox.expand(child: Text('Cell $index')),
              onReorder: (_, _) {},
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Cell 0'), findsOneWidget);
    expect(find.text('Cell 1'), findsOneWidget);

    // Column 0 flush left (0.0), Column 1 flush right (610.0)
    final col0Rect = tester.getRect(find.text('Cell 0'));
    final col1Rect = tester.getRect(find.text('Cell 1'));
    expect(col0Rect.left, 0.0);
    expect(col1Rect.right, 610.0);
  });

  testWidgets('virtualized grid reorders items on drag and drop', (tester) async {
    int? movedFrom;
    int? movedTo;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 610,
            height: 300,
            child: WidgetsVirtualizedGrid(
              itemCount: 4,
              minCrossAxisExtent: 300,
              itemHeight: 100,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              dragEnabled: true,
              itemBuilder: (_, index) => ColoredBox(
                color: Colors.blue,
                child: Center(child: Text('Card $index')),
              ),
              onReorder: (oldIndex, newIndex) {
                movedFrom = oldIndex;
                movedTo = newIndex;
              },
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    // Drag Card 0 (top-left) onto Card 3 (bottom-right)
    final startCenter = tester.getCenter(find.text('Card 0'));
    final targetCenter = tester.getCenter(find.text('Card 3'));

    final gesture = await tester.startGesture(startCenter);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveTo(targetCenter);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await settleWidgets(tester);

    expect(movedFrom, 0);
    expect(movedTo, 3);
  });

  testWidgets('virtualized grid renders pager for wide layouts', (tester) async {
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
            child: WidgetsVirtualizedGrid(
              controller: controller,
              itemCount: 40,
              minCrossAxisExtent: 300,
              itemHeight: 100,
              itemBuilder: (_, index) => Text('WideCell $index'),
              onReorder: (_, _) {},
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.byKey(const Key('smart-pager-top')), findsOneWidget);
  });
}
