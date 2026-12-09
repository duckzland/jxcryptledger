import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/dialogs/reset.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('reset dialog invokes wipe callback', (tester) async {
    var wiped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsDialogsReset(
            label: 'Reset',
            onWipe: () async => wiped = true,
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    await tester.tap(find.text('Reset'));
    await settleWidgets(tester);
    await tester.tap(find.text('Reset').last);
    await settleWidgets(tester);
    expect(wiped, isTrue);
  });
}
