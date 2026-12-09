import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/fields/textarea.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('textarea applies initial value and debounced callback', (
    tester,
  ) async {
    String? changed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsFieldsTextarea(
            title: 'Notes',
            helperText: 'Write a note',
            initialValue: 'Initial',
            maxLines: 3,
            onChanged: (value) => changed = value,
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    await tester.enterText(find.byType(TextFormField), 'Updated note');
    await tester.pump(const Duration(milliseconds: 150));
    expect(changed, 'Updated note');
  });
}
