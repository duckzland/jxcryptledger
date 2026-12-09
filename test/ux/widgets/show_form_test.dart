import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/dialogs/show_form.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('show-form dialog renders supplied form', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsDialogsShowForm(
            label: 'Create',
            tooltip: 'Create item',
            buildForm: (_) =>
                const SizedBox(width: 300, child: Text('Item form')),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    await tester.tap(find.text('Create'));
    await settleWidgets(tester);
    expect(find.text('Item form'), findsOneWidget);
  });
}
