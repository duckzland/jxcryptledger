import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/table/column.dart';
import 'package:jxledger/widgets/table/row.dart';
import 'package:jxledger/widgets/table/table.dart';
import 'package:jxledger/widgets/virtualized/table/single.dart';
import 'package:jxledger/widgets/virtualized/table/multiple.dart';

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
            child: WidgetsVirtualizedTableSingle<String>(
              vController: controller,
              data: const ['A', 'B', 'C'],
              columnCount: 1,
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
            height: 300,
            child: WidgetsVirtualizedTableMultiple<String>(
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
          ),
        ),
      ),
    );
    await settleWidgets(tester);
    expect(find.text('B'), findsOneWidget);
  });
}
