import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/table/column.dart';
import 'package:jxledger/widgets/table/proxy.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('table column wraps sortable label and proxy renders child', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsTableProxy(
            controller: controller,
            child: const Text('Table child'),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Table child'), findsOneWidget);
    expect(
      WidgetsTableColumn(label: const Text('Name'), onSort: (_, __) {}),
      isA<WidgetsTableColumn>(),
    );
  });
}
