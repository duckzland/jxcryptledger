import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/separator.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('renders separator dimensions', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: WidgetsSeparator(width: 300, height: 2)),
      ),
    );
    await settleWidgets(tester);

    expect(find.byType(WidgetsSeparator), findsOneWidget);
  });
}
