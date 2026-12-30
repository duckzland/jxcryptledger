import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/app/shaders.dart';
import 'package:jxledger/widgets/backgrounds/aurora.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/ux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WidgetsBackgroundsAuroraGrid', () {
    testWidgets('renders child inside SafeArea with shader CustomPaint when static', (tester) async {
      await pumpApp(tester, child: const WidgetsBackgroundsAurora(animate: false, child: Text('Aurora static content')));

      expect(find.text('Aurora static content'), findsOneWidget);
      expect(find.byType(SafeArea), findsOneWidget);
      expect(find.descendant(of: find.byType(WidgetsBackgroundsAurora), matching: find.byType(CustomPaint)), findsOneWidget);
    }, timeout: widgetTestTimeout);

    testWidgets('advances periodic timer when animated and stops cleanly when toggled off', (tester) async {
      await AppShaders.init();

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: WidgetsBackgroundsAurora(animate: true, targetFps: 20, child: Text('Aurora animated content'))),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Aurora animated content'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: WidgetsBackgroundsAurora(animate: false, targetFps: 20, child: Text('Aurora animated content'))),
        ),
      );
      await settleWidgets(tester);

      expect(find.text('Aurora animated content'), findsOneWidget);
    }, timeout: widgetTestTimeout);
  });
}
