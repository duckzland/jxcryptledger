import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/header.dart';
import 'package:jxledger/widgets/text/selectable.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('renders title, subtitle, selectable title, and side layout', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              WidgetsHeader(
                title: 'Bitcoin',
                subtitle: 'BTC',
                selectable: true,
              ),
              WidgetsHeader(title: 'Side', subtitle: '100', byside: true),
            ],
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Bitcoin'), findsOneWidget);
    expect(find.text('BTC'), findsOneWidget);
    expect(find.byType(WidgetsTextSelectable), findsOneWidget);
    expect(find.text('Side'), findsOneWidget);
  });
}
