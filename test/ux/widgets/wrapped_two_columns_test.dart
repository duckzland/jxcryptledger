import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/layouts/wrapped_two_columns.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('wrapped two-column delegate lays out named children', (
    tester,
  ) async {
    int rows = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 900,
            height: 300,
            child: CustomMultiChildLayout(
              delegate: WidgetsLayoutsWrappedTwoColumns(
                currentHeight: 100,
                onWrapChanged: (totalRows, height) => rows = totalRows,
              ),
              children: [
                LayoutId(id: 'left', child: const Text('Left')),
                LayoutId(id: 'right', child: const Text('Right')),
                LayoutId(id: 'middle', child: const Text('Middle')),
                LayoutId(id: 'trailing', child: const Text('Trailing')),
              ],
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Left'), findsOneWidget);
    expect(find.text('Right'), findsOneWidget);
    expect(find.text('Middle'), findsOneWidget);
    expect(find.text('Trailing'), findsOneWidget);
  });
}
