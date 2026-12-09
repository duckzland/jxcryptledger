import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/app/router.dart';
import 'package:jxledger/widgets/notify.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('success, warning, and error notifications render', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        home: const Scaffold(body: Text('Host')),
      ),
    );

    widgetsNotifySuccess('Saved');
    await settleWidgets(tester);
    expect(find.text('Saved'), findsOneWidget);

    widgetsNotifyClear();
    widgetsNotifyWarning('Warning');
    await settleWidgets(tester);
    expect(find.text('Warning'), findsOneWidget);

    widgetsNotifyClear();
    widgetsNotifyError('Failed');
    await settleWidgets(tester);
    expect(find.text('Failed'), findsOneWidget);
  });
}
