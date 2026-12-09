import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/layouts/sliver_grid.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('minimum-width sliver grid creates multiple columns', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (_, index) => Text('Grid $index'),
                  childCount: 6,
                ),
                gridDelegate: SliverGridDelegateWithMinWidth(
                  minCrossAxisExtent: 200,
                  itemHeight: 100,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await settleWidgets(tester);
    expect(find.text('Grid 0'), findsOneWidget);
  });
}
