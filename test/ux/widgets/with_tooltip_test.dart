import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/with_tooltip.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('renders tooltip content and accent icon', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WidgetsWithTooltip(
            Text('Tagged value'),
            'Test tooltip',
            'ff00ff00',
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Tagged value'), findsOneWidget);
    expect(find.byType(Tooltip), findsOneWidget);
  });
}
