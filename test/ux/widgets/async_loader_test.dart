import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/async_loader.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('future loader completes and renders child', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WidgetsAsyncLoader(
          future: Future<void>.delayed(const Duration(milliseconds: 20)),
          message: 'Loading',
          child: const Text('Loaded'),
        ),
      ),
    );

    expect(find.text('Loading'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 50));
    await settleWidgets(tester);
    expect(find.text('Loaded'), findsOneWidget);
  });

  test('indicator and mask build reusable widgets', () {
    expect(WidgetsAsyncLoader.indicator(message: 'Working'), isA<Widget>());
    expect(WidgetsAsyncLoader.mask(message: 'Working'), isA<Widget>());
  });
}
