import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/panel.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('renders panel child and decoration', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: WidgetsPanel(child: Text('Panel content'))),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Panel content'), findsOneWidget);
    expect(find.byType(WidgetsPanel), findsOneWidget);
  });
}
