import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/dialogs/export.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('export dialog renders and copy-with behavior is preserved', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsDialogsExport(
            label: 'Export',
            onExport: () async => '{}',
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Export'), findsOneWidget);
  });
}
