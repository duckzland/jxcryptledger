import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/text/flow.dart';
import 'package:jxledger/widgets/text/selectable.dart';

import '../../support/ux.dart';

void main() {
  group('WidgetsTextFlowTween', () {
    test('animates alphanumeric strings from begin to end', () {
      final tween = WidgetsTextFlowTween(begin: 'BTC', end: 'ETH');

      expect(tween.lerp(0.0), 'BTC');
      expect(tween.lerp(1.0), 'ETH');

      final mid = tween.lerp(0.5);
      expect(mid.length, 3);
      expect(mid, isNot('BTC'));
      expect(mid, isNot('ETH'));
    });

    test('handles different string lengths smoothly', () {
      final grow = WidgetsTextFlowTween(begin: 'OP', end: 'SOLANA');
      expect(grow.lerp(0.0), 'OP');
      expect(grow.lerp(1.0), 'SOLANA');
      expect(grow.lerp(0.5).length, 4);

      final shrink = WidgetsTextFlowTween(begin: 'BITCOIN', end: 'BTC');
      expect(shrink.lerp(0.0), 'BITCOIN');
      expect(shrink.lerp(1.0), 'BTC');
      expect(shrink.lerp(0.5).length, 3);
    });

    test('snaps non-alphabet characters cleanly at midpoint', () {
      final tween = WidgetsTextFlowTween(begin: 'BTC-USD', end: 'BTC/EUR');

      expect(tween.lerp(0.0), 'BTC-USD');
      expect(tween.lerp(1.0), 'BTC/EUR');
      expect(tween.lerp(0.2)[3], '-');
      expect(tween.lerp(0.8)[3], '/');
    });

    test('handles null begin and identical strings without mutation', () {
      final noBegin = WidgetsTextFlowTween(end: 'LINK');
      expect(noBegin.lerp(0.0), 'LINK');
      expect(noBegin.lerp(0.5), 'LINK');
      expect(noBegin.lerp(1.0), 'LINK');

      final empty = WidgetsTextFlowTween(begin: '', end: '');
      expect(empty.lerp(0.5), '');
    });
  });

  group('WidgetsTextFlow', () {
    testWidgets('renders prefix, suffix, and toggles selectable text', (tester) async {
      await pumpApp(
        tester,
        child: const WidgetsTextFlow(
          begin: 'BTC',
          end: 'ETH',
          prefix: '[',
          suffix: ']',
          duration: Duration(milliseconds: 100),
          selectable: true,
        ),
      );

      expect(find.text('[ETH]'), findsOneWidget);
      expect(find.byType(WidgetsTextSelectable), findsOneWidget);

      await pumpApp(
        tester,
        child: const WidgetsTextFlow(begin: 'BTC', end: 'SOL', duration: Duration(milliseconds: 100), selectable: false),
      );

      expect(find.text('SOL'), findsOneWidget);
      expect(find.byType(WidgetsTextSelectable), findsNothing);
    }, timeout: widgetTestTimeout);
  });
}
