import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/fields/accent_colors.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('accent color field selects and reports a color', (tester) async {
    Color? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 500,
            child: WidgetsFieldsAccentColors(
              initialValue: Colors.transparent,
              onChange: (color) => selected = color,
            ),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.byType(GestureDetector), findsWidgets);
    await tester.tap(find.byType(GestureDetector).at(1));
    await settleWidgets(tester);
    expect(selected, isNotNull);
  });
}
