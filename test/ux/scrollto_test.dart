import 'package:jxledger/app/layout.dart';
import 'package:jxledger/core/locator.dart';
import 'package:jxledger/core/scrollto.dart';
import 'package:jxledger/system/settings/states.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../faker/controllers.dart';
import '../support/ux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final locator = CoreLocator.get;

  setUp(() async {
    locator.reset();
    locator.registerSingleton<StateController>(StateControllerFaker());

    AppLayout.setActions = (_) {};
    AppLayout.setTitle = (_) {};
  });

  tearDown(() async {
    AppLayout.setActions = null;
    AppLayout.setTitle = null;
    locator.reset();
  });

  Future<void> pumpPage(WidgetTester tester, {required Widget child}) => pumpApp(tester, child: child);

  testWidgets('ScrollTo moves to start and end', (tester) async {
    final scroll = CoreScrollTo('scroll-ux');
    addTearDown(scroll.dispose);

    await pumpPage(
      tester,
      child: SizedBox(
        width: 100,
        height: 200,
        child: SingleChildScrollView(
          controller: scroll.controller,
          child: Column(children: [for (var i = 0; i < 20; i++) SizedBox(height: 50, width: 100, child: Text('Item $i'))]),
        ),
      ),
    );

    scroll.toOffset(300);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(scroll.controller.offset, 300.0);

    scroll.toStart();
    await tester.pump(const Duration(milliseconds: 100));
    await settleWidgets(tester);
    expect(scroll.controller.offset, 0.0);
  }, timeout: widgetTestTimeout);
}
