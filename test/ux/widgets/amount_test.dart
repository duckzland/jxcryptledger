import 'package:jxledger/core/decimal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/fields/amount.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('amount field supports initial value, max, clean, reverse, and mode switch actions', (tester) async {
    String? changed;
    var modeSwitches = 0;
    var reversedCount = 0;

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
            allowReverse: true,
            allowMode: true,
            modeText: 'Switch input mode',
            onChanged: (value) => changed = value,
            onReversing: () => reversedCount++,
            onModeChange: () => modeSwitches++,
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    // 1. Initial value renders formatted
    expect(find.text('12.5'), findsOneWidget);

    // 2. Mode switch button triggers onModeChange
    await tester.tap(find.byTooltip('Switch input mode'));
    await settleWidgets(tester);
    expect(modeSwitches, 1);

    // 3. Reverse action inverts value and triggers onReversing
    await tester.tap(find.byTooltip('Reverse amount'));
    await settleWidgets(tester);
    expect(find.text('0.08'), findsOneWidget);
    expect(reversedCount, 1);

    // 4. Use maximum amount sets exact 18-decimal string
    await tester.tap(find.byTooltip('Use maximum amount'));
    await settleWidgets(tester);
    expect(find.text('100.123456789012345678'), findsOneWidget);
    expect(changed, '100.123456789012345678');

    // 5. Reset amount clears field
    await tester.tap(find.byTooltip('Reset amount'));
    await settleWidgets(tester);
    expect(find.text('100.123456789012345678'), findsNothing);
    expect(changed, '');
  });

  testWidgets('amount field hides mode switch when allowMode is false and blocks interaction when disabled', (tester) async {
    var modeSwitches = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsFieldsAmount(
            title: 'Amount',
            helperText: 'Enter amount',
            initialValue: '50',
            enabled: false,
            allowMode: false,
            modeText: 'Switch input mode',
            onModeChange: () => modeSwitches++,
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.byTooltip('Switch input mode'), findsNothing);
    expect(find.byTooltip('Use maximum amount'), findsNothing);
    expect(find.byTooltip('Reset amount'), findsNothing);
    expect(modeSwitches, 0);
  });
}
