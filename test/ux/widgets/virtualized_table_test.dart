import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/table/column.dart';
import 'package:jxledger/widgets/table/row.dart';
import 'package:jxledger/widgets/table/table.dart';
import 'package:jxledger/widgets/virtualized/table.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('single virtualized table renders rows', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: WidgetsVirtualizedTable<String>(
              vController: controller,
              data: const ['A', 'B', 'C'],
              columnCount: 1,
              lateRefresh: true,
              rowBuilder: (value) => WidgetsTableRow(cells: [Text(value)]),
              childBuilder: (rows, hController) => WidgetsTable(
                columns: const [WidgetsTableColumn(label: Text('Value'))],
                rows: rows,
              ),
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('multiple virtualized table renders rows', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 900,
            child: Stack(
              children: [
                WidgetsVirtualizedTable<String>(
                  vController: controller,
                  positionTop: 0,
                  data: const ['A', 'B', 'C'],
                  columnCount: 1,
                  rowBuilder: (value) => WidgetsTableRow(cells: [Text(value)]),
                  childBuilder: (rows, hController) => WidgetsTable(
                    columns: const [WidgetsTableColumn(label: Text('Value'))],
                    rows: rows,
                  ),
                ),
                WidgetsVirtualizedTable<String>(
                  vController: controller,
                  positionTop: 300,
                  data: const ['AA', 'BB', 'CC'],
                  columnCount: 1,
                  rowBuilder: (value) => WidgetsTableRow(cells: [Text(value)]),
                  childBuilder: (rows, hController) => WidgetsTable(
                    columns: const [WidgetsTableColumn(label: Text('Value'))],
                    rows: rows,
                  ),
                ),
                WidgetsVirtualizedTable<String>(
                  vController: controller,
                  positionTop: 600,
                  data: const ['AAA', 'BBB', 'CCC'],
                  columnCount: 1,
                  rowBuilder: (value) => WidgetsTableRow(cells: [Text(value)]),
                  childBuilder: (rows, hController) => WidgetsTable(
                    columns: const [WidgetsTableColumn(label: Text('Value'))],
                    rows: rows,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);
    expect(find.text('BBB'), findsOneWidget);
  });
}
