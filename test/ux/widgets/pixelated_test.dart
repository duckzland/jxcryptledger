import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/backgrounds/pixelated.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('pixelated background renders child and color change', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WidgetsBackgroundsPixelated(
            color: Colors.green,
            child: Text('Pixel child'),
          ),
        ),
      ),
    );
    await settleWidgets(tester);
    expect(find.text('Pixel child'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WidgetsBackgroundsPixelated(
            color: Colors.red,
            child: Text('Pixel child'),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Pixel child'), findsOneWidget);
  });
}
