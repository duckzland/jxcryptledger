import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/backgrounds/gridorbs.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/ux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WidgetsBackgroundsGridOrbs', () {
    testWidgets('renders glow orbs, subtle grid CustomPaint, and child inside SafeArea', (tester) async {
      await pumpApp(tester, child: const WidgetsBackgroundsGridOrbs(child: Text('GridOrbs content')));

      expect(find.text('GridOrbs content'), findsOneWidget);
      expect(find.byType(SafeArea), findsOneWidget);
      expect(find.descendant(of: find.byType(WidgetsBackgroundsGridOrbs), matching: find.byType(IgnorePointer)), findsNWidgets(2));
      expect(find.descendant(of: find.byType(WidgetsBackgroundsGridOrbs), matching: find.byType(CustomPaint)), findsOneWidget);
    }, timeout: widgetTestTimeout);

    testWidgets('omits grid CustomPaint when showGrid is false and applies custom backgroundColor', (tester) async {
      await pumpApp(
        tester,
        child: const WidgetsBackgroundsGridOrbs(
          backgroundColor: Colors.black,
          primaryGlowColor: Colors.blue,
          secondaryGlowColor: Colors.green,
          showGrid: false,
          gridSpacing: 48.0,
          child: Text('No grid content'),
        ),
      );

      expect(find.text('No grid content'), findsOneWidget);
      expect(find.descendant(of: find.byType(WidgetsBackgroundsGridOrbs), matching: find.byType(IgnorePointer)), findsNWidgets(2));
      expect(find.descendant(of: find.byType(WidgetsBackgroundsGridOrbs), matching: find.byType(CustomPaint)), findsNothing);

      final container = tester.widget<Container>(
        find.descendant(of: find.byType(WidgetsBackgroundsGridOrbs), matching: find.byType(Container)).first,
      );
      expect(container.color, Colors.black);
    }, timeout: widgetTestTimeout);
  });
}
