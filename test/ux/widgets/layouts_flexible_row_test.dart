import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/layouts/flexible_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/ux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WidgetsLayoutFlexibleRow', () {
    testWidgets('renders single horizontal Row when width > breakpoint', (tester) async {
      bool? capturedNarrow;

      await pumpApp(
        tester,
        surfaceSize: const Size(800, 300),
        child: WidgetsLayoutFlexibleRow(
          breakpoint: 560,
          left: (isNarrow, _) {
            capturedNarrow = isNarrow;
            return const [Text('Left')];
          },
          middle: (_, _) => const [Text('Middle')],
          right: (_, _) => const [Text('Right')],
        ),
      );

      expect(capturedNarrow, isFalse);
      expect(find.byType(Column), findsNothing);
      expect(find.byType(Expanded), findsOneWidget);
      expect(find.text('Left'), findsOneWidget);
      expect(find.text('Middle'), findsOneWidget);
      expect(find.text('Right'), findsOneWidget);

      final leftY = tester.getCenter(find.text('Left')).dy;
      final middleY = tester.getCenter(find.text('Middle')).dy;
      final rightY = tester.getCenter(find.text('Right')).dy;

      expect(leftY, closeTo(middleY, 1.0));
      expect(middleY, closeTo(rightY, 1.0));
    }, timeout: widgetTestTimeout);

    testWidgets('stacks middle below left/right by default when width <= breakpoint', (tester) async {
      bool? capturedNarrow;

      await pumpApp(
        tester,
        surfaceSize: const Size(500, 300),
        child: WidgetsLayoutFlexibleRow(
          breakpoint: 560,
          left: (isNarrow, _) {
            capturedNarrow = isNarrow;
            return const [Text('Left')];
          },
          middle: (_, _) => const [Text('Middle')],
          right: (_, _) => const [Text('Right')],
        ),
      );

      expect(capturedNarrow, isTrue);
      expect(find.byType(Column), findsOneWidget);

      final leftY = tester.getCenter(find.text('Left')).dy;
      final rightY = tester.getCenter(find.text('Right')).dy;
      final middleY = tester.getCenter(find.text('Middle')).dy;

      expect(leftY, closeTo(rightY, 1.0));
      expect(middleY, greaterThan(leftY));
    }, timeout: widgetTestTimeout);

    testWidgets('keeps middle inline when stackOnNarrowMiddle is false', (tester) async {
      await pumpApp(
        tester,
        surfaceSize: const Size(500, 300),
        child: WidgetsLayoutFlexibleRow(
          stackOnNarrowMiddle: false,
          left: (_, _) => const [Text('Left')],
          middle: (_, _) => const [Text('Middle')],
          right: (_, _) => const [Text('Right')],
        ),
      );

      expect(find.byType(Expanded), findsOneWidget);

      final leftY = tester.getCenter(find.text('Left')).dy;
      final middleY = tester.getCenter(find.text('Middle')).dy;
      final rightY = tester.getCenter(find.text('Right')).dy;

      expect(leftY, closeTo(middleY, 1.0));
      expect(middleY, closeTo(rightY, 1.0));
    }, timeout: widgetTestTimeout);

    testWidgets('stacks left and right vertically when stackOnNarrowLeft and stackOnNarrowRight are true', (tester) async {
      await pumpApp(
        tester,
        surfaceSize: const Size(500, 300),
        child: WidgetsLayoutFlexibleRow(
          stackOnNarrowLeft: true,
          stackOnNarrowMiddle: true,
          stackOnNarrowRight: true,
          centerOnNarrowLeft: true,
          centerOnNarrowMiddle: true,
          centerOnNarrowRight: true,
          left: (_, _) => const [Text('Left')],
          middle: (_, _) => const [Text('Middle')],
          right: (_, _) => const [Text('Right')],
        ),
      );

      final leftY = tester.getCenter(find.text('Left')).dy;
      final rightY = tester.getCenter(find.text('Right')).dy;
      final middleY = tester.getCenter(find.text('Middle')).dy;

      expect(leftY, lessThan(rightY));
      expect(rightY, lessThan(middleY));
      expect(find.byType(Center), findsWidgets);
    }, timeout: widgetTestTimeout);
  });
}
