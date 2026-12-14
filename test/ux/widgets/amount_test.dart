import 'package:jxledger/core/decimal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/fields/amount.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('amount field supports initial value, max, and clean actions', (tester) async {
    String? changed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsFieldsAmount(
            title: 'Amount',
            helperText: 'Enter amount',
            initialValue: '12.5',
            suffixText: 'USD',
            useMax: CoreDecimal.parse('100.123456789012345678'),
            allowClean: true,
            onChanged: (value) => changed = value,
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('12.5'), findsOneWidget);
    await tester.tap(find.byTooltip('Use maximum amount'));
    await settleWidgets(tester);
    expect(find.text('100.123456789012345678'), findsOneWidget);
    expect(changed, '100.123456789012345678');

    await tester.tap(find.byTooltip('Reset amount'));
    await settleWidgets(tester);
    expect(find.text('100.123456789012345678'), findsNothing);
  });
}
