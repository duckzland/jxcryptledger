import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/action_bar.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('action bar renders all action regions', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WidgetsActionBar(
            leftActions: Text('Left'),
            mainActions: Text('Main'),
            rightActions: Text('Right'),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Left'), findsOneWidget);
    expect(find.text('Main'), findsOneWidget);
    expect(find.text('Right'), findsOneWidget);
  });

  testWidgets('action bar adapts to a narrow width', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WidgetsActionBar(
            leftActions: Text('Left'),
            mainActions: Text('Main'),
            rightActions: Text('Right'),
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.byType(CustomScrollView), findsOneWidget);
  });
}
