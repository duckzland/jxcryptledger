import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/panel.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/ux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WidgetsPanel', () {
    testWidgets('renders frosted shader CustomPaint and custom padding by default', (tester) async {
      await pumpApp(
        tester,
        child: const WidgetsPanel(padding: EdgeInsets.all(24), child: Text('Frosted panel')),
      );

      expect(find.text('Frosted panel'), findsOneWidget);
      expect(find.descendant(of: find.byType(WidgetsPanel), matching: find.byType(CustomPaint)), findsOneWidget);
      expect(find.descendant(of: find.byType(WidgetsPanel), matching: find.byType(Container)), findsNothing);

      final padding = tester.widget<Padding>(find.descendant(of: find.byType(WidgetsPanel), matching: find.byType(Padding)).first);
      expect(padding.padding, const EdgeInsets.all(24));
    }, timeout: widgetTestTimeout);

    testWidgets('renders solid Container with ContinuousRectangleBorder when frosted is false', (tester) async {
      await pumpApp(
        tester,
        child: const WidgetsPanel(
          frosted: false,
          background: Colors.black,
          borderColor: Colors.blue,
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Text('Solid panel'),
        ),
      );

      expect(find.text('Solid panel'), findsOneWidget);
      expect(find.descendant(of: find.byType(WidgetsPanel), matching: find.byType(CustomPaint)), findsNothing);

      final container = tester.widget<Container>(find.descendant(of: find.byType(WidgetsPanel), matching: find.byType(Container)).first);
      expect(container.padding, const EdgeInsets.symmetric(horizontal: 20, vertical: 12));

      final decoration = container.decoration as ShapeDecoration;
      expect(decoration.color, Colors.black);
      expect(decoration.shape, isA<ContinuousRectangleBorder>());
    }, timeout: widgetTestTimeout);
  });
}
