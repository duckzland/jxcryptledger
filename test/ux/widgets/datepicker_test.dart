import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/fields/datepicker.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('datepicker renders initial date and opens picker', (
    tester,
  ) async {
    DateTime? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsFieldsDatepicker(
            labelText: 'Date',
            initialDate: DateTime(2026, 12, 2),
            firstDate: DateTime(2020),
            lastDate: DateTime(2030),
            onSelected: (date) => selected = date,
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('02/12/2026'), findsOneWidget);
    await tester.tap(find.byType(TextFormField));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(selected, isNotNull);
  });
}
