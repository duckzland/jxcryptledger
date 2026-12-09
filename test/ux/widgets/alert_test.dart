import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/dialogs/alert.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('alert dialog confirms action', (tester) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsDialogsAlert<void>(
            label: 'Delete',
            tooltip: 'Delete item',
            dialogTitle: 'Delete item?',
            dialogMessage: 'This action cannot be undone.',
            dialogConfirmLabel: 'Confirm',
            actionCompleteCallback: () => completed = true,
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    await tester.tap(find.text('Delete'));
    await settleWidgets(tester);
    expect(find.text('Delete item?'), findsOneWidget);

    await tester.tap(find.text('Confirm'));
    await settleWidgets(tester);
    expect(completed, isTrue);
  });
}
