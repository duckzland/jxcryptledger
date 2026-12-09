import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/core/mode.dart';
import 'package:jxledger/ipc/server.dart';
import 'package:jxledger/system/error/controller.dart';
import 'package:jxledger/system/error/page.dart';
import 'package:jxledger/system/unlock/controller.dart';
import 'package:jxledger/system/unlock/page.dart';

import '../../faker/runtime.dart';
import '../../support/ux.dart';

void main() {
  final locator = GetIt.instance;
  late TestRuntime runtime;

  setUp(() async {
    runtime = await bootTestRuntime();
    locator.registerSingleton<IpcServer>(IpcServer());
  });

  tearDown(() async {
    await runtime.dispose();
    await locator.reset();
  });

  testWidgets('unlock page renders first-run registration UI', (tester) async {
    CoreMode.isFirstRun = true;
    locator.registerSingleton<SystemUnlockController>(_UnlockControllerFaker());

    await tester.pumpWidget(const MaterialApp(home: SystemUnlockPage()));
    await settleWidgets(tester);

    expect(find.text('Welcome!'), findsOneWidget);
    expect(
      find.text('Create a password for securing your vault'),
      findsOneWidget,
    );
    expect(find.text('Create Vault'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'password',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Confirm Password'),
      'password',
    );
    await settleWidgets(tester);
    expect(find.text('Create Vault'), findsOneWidget);
  }, timeout: widgetTestTimeout);

  testWidgets(
    'unlock page renders unlock UI and invalid password error',
    (tester) async {
      CoreMode.isFirstRun = false;
      locator.registerSingleton<SystemUnlockController>(
        _UnlockControllerFaker(allowUnlock: false),
      );

      await tester.pumpWidget(const MaterialApp(home: SystemUnlockPage()));
      await settleWidgets(tester);

      expect(find.text('Please enter password to unlock'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'invalid',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settleWidgets(tester);

      expect(find.text('Invalid password'), findsOneWidget);
    },
    timeout: widgetTestTimeout,
  );

  testWidgets(
    'error page renders critical recovery instructions',
    (tester) async {
      locator.registerSingleton<SystemErrorController>(SystemErrorController());
      await tester.pumpWidget(const MaterialApp(home: SystemErrorPage()));
      await settleWidgets(tester);

      expect(find.text('Critical Error'), findsOneWidget);
      expect(find.textContaining('Oops, something went wrong'), findsOneWidget);
      expect(find.textContaining('restart the app'), findsOneWidget);
    },
    timeout: widgetTestTimeout,
  );
}

class _UnlockControllerFaker extends SystemUnlockController {
  final bool allowUnlock;

  _UnlockControllerFaker({this.allowUnlock = true});

  @override
  bool get unlocked => allowUnlock;

  @override
  bool get isFirstRun => CoreMode.isFirstRun;

  @override
  Future<void> init() async {
    notifyListeners();
  }

  @override
  Future<bool> unlock(String password) async => allowUnlock;
}
