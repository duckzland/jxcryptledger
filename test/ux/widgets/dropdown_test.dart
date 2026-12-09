import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/buttons/dropdown.dart';
import 'package:jxledger/widgets/dialogs/alert.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('dropdown exposes overflow actions', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WidgetsButtonsDropdown(
            maxVisible: 1,
            iconWidth: 34,
            iconHeight: 34,
            menuWidth: 130,
            children: [
              WidgetsDialogsAlert(label: 'Delete', tooltip: 'Delete'),
              WidgetsDialogsAlert(label: 'Reset', tooltip: 'Reset'),
              WidgetsDialogsAlert(label: 'Export', tooltip: 'Export'),
            ],
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.byType(IconButton), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    await settleWidgets(tester);
    expect(find.text('Reset'), findsWidgets);
  });
}
