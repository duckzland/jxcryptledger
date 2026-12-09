import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/screens/empty.dart';
import 'package:jxledger/widgets/screens/notice.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('notice screen invokes callback', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsScreensNotice(
            title: 'No data available',
            btnTitle: 'Download',
            btnCallback: () async => pressed++,
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('No data available'), findsOneWidget);
    await tester.tap(find.text('Download'));
    await settleWidgets(tester);
    expect(pressed, 1);
  });

  testWidgets('empty screen renders add and import actions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsScreensEmpty(
            title: 'Nothing here',
            addTitle: 'Add New',
            addTooltip: 'Add item',
            addEvaluator: () => true,
            addForm: (_) => const SizedBox.shrink(),
            importTitle: 'Import',
            importTooltip: 'Import items',
            importEvaluator: () => true,
            importCallback: (_) async {},
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Nothing here'), findsOneWidget);
    expect(find.text('Add New'), findsOneWidget);
    expect(find.text('Import'), findsOneWidget);
  });
}
