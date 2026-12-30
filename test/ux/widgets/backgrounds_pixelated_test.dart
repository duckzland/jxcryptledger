import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/app/shaders.dart';
import 'package:jxledger/widgets/backgrounds/pixelated.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/ux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WidgetsBackgroundsPixelated', () {
    testWidgets('renders child with CustomPaint when shader is loaded', (tester) async {
      await pumpApp(
        tester,
        child: const WidgetsBackgroundsPixelated(
          color: Colors.blue,
          borderColor: Colors.white,
          borderWidth: 2.0,
          radius: 8.0,
          child: Text('Pixelated content'),
        ),
      );

      expect(find.text('Pixelated content'), findsOneWidget);
      expect(find.descendant(of: find.byType(WidgetsBackgroundsPixelated), matching: find.byType(CustomPaint)), findsOneWidget);
      expect(
        find.descendant(of: find.byType(WidgetsBackgroundsPixelated), matching: find.byType(TweenAnimationBuilder<double>)),
        findsNothing,
      );
    }, timeout: widgetTestTimeout);

    testWidgets('animates color transition via TweenAnimationBuilder and settles', (tester) async {
      await AppShaders.init();
      Color activeColor = Colors.blue;
      late StateSetter setHostState;

      await pumpApp(
        tester,
        child: StatefulBuilder(
          builder: (context, setState) {
            setHostState = setState;
            return WidgetsBackgroundsPixelated(
              color: activeColor,
              duration: const Duration(milliseconds: 300),
              child: const Text('Transition content'),
            );
          },
        ),
      );

      setHostState(() => activeColor = Colors.green);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(
        find.descendant(of: find.byType(WidgetsBackgroundsPixelated), matching: find.byType(TweenAnimationBuilder<double>)),
        findsOneWidget,
      );

      await settleWidgets(tester);

      expect(find.text('Transition content'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(WidgetsBackgroundsPixelated), matching: find.byType(TweenAnimationBuilder<double>)),
        findsNothing,
      );
    }, timeout: widgetTestTimeout);
  });
}
