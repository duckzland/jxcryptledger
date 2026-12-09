import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/text/balance.dart';
import 'package:jxledger/widgets/text/selectable.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('selectable text renders selectable content', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: WidgetsTextSelectable('Selectable value')),
      ),
    );
    await settleWidgets(tester);
    expect(find.text('Selectable value'), findsOneWidget);
  });

  testWidgets(
    'balance text renders profit, loss, equal, and hidden-prefix modes',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                WidgetsTextBalance(text: '10%', value: 1, comparator: 0),
                WidgetsTextBalance(text: '10%', value: -1, comparator: 0),
                WidgetsTextBalance(text: '10%', value: 0, comparator: 0),
                WidgetsTextBalance(text: '10%', value: 1, hidePrefix: true),
              ],
            ),
          ),
        ),
      );
      await settleWidgets(tester);

      expect(find.text('+10%'), findsOneWidget);
      expect(find.text('10%'), findsNWidgets(3));
    },
  );
}
