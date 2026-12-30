import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/layouts/adaptive_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/ux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WidgetsLayoutAdaptiveRow', () {
    testWidgets('renders horizontal Row with expanded sides when width > 760', (tester) async {
      await pumpApp(
        tester,
        surfaceSize: const Size(1000, 300),
        child: const WidgetsLayoutAdaptiveRow(leftActions: Text('Left'), mainActions: Text('Main'), rightActions: Text('Right')),
      );

      expect(find.byType(Row), findsOneWidget);
      expect(find.byType(CustomScrollView), findsNothing);
      expect(find.byType(Expanded), findsNWidgets(2));
      expect(find.text('Left'), findsOneWidget);
      expect(find.text('Main'), findsOneWidget);
      expect(find.text('Right'), findsOneWidget);

      final leftX = tester.getTopLeft(find.text('Left')).dx;
      final mainX = tester.getCenter(find.text('Main')).dx;
      final rightX = tester.getTopRight(find.text('Right')).dx;

      expect(leftX, lessThan(mainX));
      expect(mainX, lessThan(rightX));
    }, timeout: widgetTestTimeout);

    testWidgets('switches to horizontal CustomScrollView when width <= 760', (tester) async {
      await pumpApp(
        tester,
        surfaceSize: const Size(700, 300),
        child: const WidgetsLayoutAdaptiveRow(
          centering: true,
          leftActions: Text('Left'),
          mainActions: Text('Main'),
          rightActions: Text('Right'),
        ),
      );

      expect(find.byType(CustomScrollView), findsOneWidget);
      final scrollView = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
      expect(scrollView.scrollDirection, Axis.horizontal);
      expect(scrollView.center, isNull);
      expect(scrollView.shrinkWrap, isTrue);
    }, timeout: widgetTestTimeout);

    testWidgets('enables CustomScrollView center anchor when width <= 560 and centering is true', (tester) async {
      await pumpApp(
        tester,
        surfaceSize: const Size(500, 300),
        child: const WidgetsLayoutAdaptiveRow(
          centering: true,
          leftActions: Text('Left'),
          mainActions: Text('Main'),
          rightActions: Text('Right'),
        ),
      );

      final scrollView = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
      expect(scrollView.center, isNotNull);
      expect(scrollView.shrinkWrap, isFalse);
      expect(find.text('Main'), findsOneWidget);
    }, timeout: widgetTestTimeout);

    testWidgets('disables centering and shrinkWrap when fewer than 2 action slots are provided', (tester) async {
      await pumpApp(
        tester,
        surfaceSize: const Size(500, 300),
        child: const WidgetsLayoutAdaptiveRow(centering: true, mainActions: Text('OnlyMain')),
      );

      final scrollView = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
      expect(scrollView.center, isNull);
      expect(scrollView.shrinkWrap, isFalse);
      expect(find.text('OnlyMain'), findsOneWidget);
    }, timeout: widgetTestTimeout);
  });
}
