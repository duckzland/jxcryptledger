import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/virtualized/tree.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('virtualized tree renders visible nodes and indentation', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    // Sample hierarchy:
    // 0: Root A (depth 0)
    // 1:   Child A1 (depth 1)
    // 2:     Grandchild A1a (depth 2)
    // 3:   Child A2 (depth 1)
    // 4: Root B (depth 0)
    const depths = [0, 1, 2, 1, 0];
    const ids = ['a', 'a1', 'a1a', 'a2', 'b'];
    const parentIds = <String?>[null, 'a', 'a1', 'a', null];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: WidgetsVirtualizedTree(
              controller: controller,
              itemCount: 5,
              indentWidth: 24.0,
              itemHeightBuilder: (_, _) => 50,
              depthBuilder: (i) => depths[i],
              idBuilder: (i) => ids[i],
              parentIdBuilder: (i) => parentIds[i],
              itemBuilder: (_, index, _, _) => Text('Node $index'),
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Node 0'), findsOneWidget);
    expect(find.text('Node 2'), findsOneWidget);

    // Verify depth 2 node is indented by 2 * 24 = 48px relative to depth 0 node
    final rootLeft = tester.getTopLeft(find.text('Node 0')).dx;
    final grandChildLeft = tester.getTopLeft(find.text('Node 2')).dx;
    expect(grandChildLeft - rootLeft, 48.0);
  });

  testWidgets('virtualized tree works with sameHeight and renders pager on wide layout', (tester) async {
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
            child: WidgetsVirtualizedTree(
              controller: controller,
              itemCount: 20,
              sameHeight: true,
              pagerHeights: const [50.0],
              depthBuilder: (i) => i % 2,
              idBuilder: (i) => 'id_$i',
              parentIdBuilder: (i) => i.isOdd ? 'id_${i - 1}' : null,
              itemBuilder: (_, index, _, _) => Text('TreeRow $index'),
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('TreeRow 0'), findsOneWidget);
    expect(find.byKey(const Key('smart-pager-top')), findsOneWidget);
  });
}
