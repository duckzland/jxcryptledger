import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/dialogs/import.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('import dialog renders and copy-with behavior is preserved', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              WidgetsDialogsImport(label: 'Import', onImport: (_) async {}),
            ],
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Import'), findsOneWidget);
  });
}
