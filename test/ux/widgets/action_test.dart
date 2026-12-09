import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/buttons/action.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('button evaluates primary state and executes callback', (
    tester,
  ) async {
    var pressed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsButtonsAction(
            label: 'Run',
            tooltip: 'Run action',
            evaluator: (state) => state.primary(),
            onPressed: (_) async => pressed++,
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    await tester.tap(find.text('Run'));
    await settleWidgets(tester);
    expect(pressed, 1);
    expect(find.byTooltip('Run action'), findsOneWidget);
  });

  testWidgets('disabled button does not execute callback', (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsButtonsAction(
            label: 'Disabled',
            evaluator: (state) => state.disable(),
            onPressed: (_) => pressed = true,
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    await tester.tap(find.text('Disabled'), warnIfMissed: false);
    await settleWidgets(tester);
    expect(pressed, isFalse);
  });
}
