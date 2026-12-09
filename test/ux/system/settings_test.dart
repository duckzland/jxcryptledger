import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/app/layout.dart';
import 'package:jxledger/app/router.dart';
import 'package:jxledger/ipc/server.dart';
import 'package:jxledger/system/settings/controller.dart';
import 'package:jxledger/system/settings/keys.dart';
import 'package:jxledger/system/settings/model.dart';
import 'package:jxledger/system/settings/page.dart';
import 'package:jxledger/system/settings/repository.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../faker/runtime.dart';
import '../../faker/controllers.dart';
import '../../support/ux.dart';

void main() {
  final locator = GetIt.instance;
  late TestRuntime runtime;
  late SettingsRepository repository;
  late SettingsController controller;
  setUp(() async {
    runtime = await bootTestRuntime();
    locator.registerSingleton<IpcServer>(IpcServer());
    locator.registerSingleton<StateController>(StateControllerFaker());

    repository = SettingsRepository()
      ..box = runtime.box<SettingsModel>('system_ux_settings');
    controller = SettingsController(repository)..start();
    locator.registerSingleton<SettingsController>(controller);

    AppLayout.setTitle = (_) {};
    AppLayout.setActions = (_) {};
  });

  tearDown(() async {
    AppLayout.setActions = null;
    AppLayout.setTitle = null;
    controller.dispose();
    await runtime.dispose();
    await locator.reset();
  });

  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        home: const Scaffold(body: SettingsPage()),
      ),
    );
    await settleWidgets(tester);
  }

  testWidgets(
    'settings page renders editable fields and save button',
    (tester) async {
      await pumpSettings(tester);

      expect(find.text('Cryptos Endpoint'), findsOneWidget);
      expect(find.text('Exchange Endpoint'), findsOneWidget);
    },
    timeout: widgetTestTimeout,
  );

  testWidgets(
    'editing and saving an endpoint updates the settings repository',
    (tester) async {
      await pumpSettings(tester);

      final textField = find.byType(TextFormField).first;
      await tester.enterText(textField, 'https://example.com/custom/cryptos');
      await settleWidgets(tester);

      await tester.drag(find.byType(ListView), const Offset(0, -5000));
      await settleWidgets(tester);
      final saveButton = find.byKey(const ValueKey('settings-save-button'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await settleWidgets(tester);

      expect(
        repository.getByKey<String>(SettingKey.dataEndpoint),
        'https://example.com/custom/cryptos',
      );
    },
    timeout: widgetTestTimeout,
  );
}
