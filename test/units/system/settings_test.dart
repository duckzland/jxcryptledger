import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/system/settings/adapter.dart';
import 'package:jxledger/system/settings/controller.dart';
import 'package:jxledger/system/settings/keys.dart';
import 'package:jxledger/system/settings/model.dart';
import 'package:jxledger/system/settings/repository.dart';
import 'package:jxledger/system/settings/states.dart';
import 'package:jxledger/ipc/protocol/reader.dart';
import 'package:jxledger/ipc/protocol/writer.dart';

import '../../faker/runtime.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('SettingKey definitions and models validate values', () {
    expect(SettingKey.dataEndpoint.validator!('not-a-url'), isNotNull);
    expect(
      SettingKey.dataEndpoint.validator!('https://example.com/api'),
      isNull,
    );
    expect(SettingKey.authorizationKey.defaultValue, '');

    final model = SettingsModel(
      keyId: SettingKey.dataEndpoint.id,
      type: SettingKey.dataEndpoint.type,
      value: 'https://example.com/api',
    );
    expect(model.uuid, SettingKey.dataEndpoint.id);
    expect(model.toJson(), {
      'keyId': 'dataEndpoint',
      'type': SettingType.string.index,
      'value': 'https://example.com/api',
    });

    expect(
      () =>
          SettingsModel(keyId: 'unknown', type: SettingType.string, value: 'x'),
      throwsA(isA<ValidationException>()),
    );
  });

  test('SettingsAdapter round-trips every setting type', () {
    final cases = <SettingsModel>[
      SettingsModel(
        keyId: SettingKey.dataEndpoint.id,
        type: SettingType.string,
        value: 'https://example.com',
      ),
      SettingsModel(
        keyId: SettingKey.states.id,
        type: SettingType.list,
        value: const ['a', 'b'],
      ),
      SettingsModel(
        keyId: SettingKey.migrateVersion.id,
        type: SettingType.integer,
        value: 3,
      ),
    ];

    for (final original in cases) {
      final writer = IpcWriter();
      SettingsAdapter().write(writer, original);
      final decoded = SettingsAdapter().read(IpcReader(writer.toBytes()));
      expect(decoded.keyId, original.keyId);
      expect(decoded.type, original.type);
      expect(decoded.value, original.value);
    }
  });

  test(
    'SettingsRepository saves, retrieves, clears, imports, and exports',
    () async {
      final runtime = await bootTestRuntime();
      final repository = SettingsRepository()
        ..box = runtime.box<SettingsModel>('system_units_settings');

      await repository.save(
        SettingKey.dataEndpoint,
        'https://example.com/custom',
      );
      expect(
        repository.getByKey<String>(SettingKey.dataEndpoint),
        'https://example.com/custom',
      );

      await repository.save(SettingKey.authorizationKey, 'secret-token');
      await repository.save(SettingKey.dataEndpoint, 'invalid-url');
      expect(
        repository.getByKey<String>(SettingKey.dataEndpoint),
        'https://example.com/custom',
      );

      final exported = await repository.export();
      expect(exported, contains('authorizationKey'));
      expect(repository.isEmpty(), isFalse);

      await repository.clear();
      expect(
        repository.getByKey<String>(SettingKey.dataEndpoint),
        SettingKey.dataEndpoint.defaultValue,
      );
      expect(repository.isEmpty(), isTrue);

      await repository.import(
        '[{"keyId":"dataEndpoint","type":0,"value":"https://imported.example/api"}]',
      );
      expect(
        repository.getByKey<String>(SettingKey.dataEndpoint),
        'https://imported.example/api',
      );

      await runtime.dispose();
    },
  );

  test('StateController stores, loads, removes, and clears state', () async {
    final runtime = await bootTestRuntime();
    final repository = SettingsRepository()
      ..box = runtime.box<SettingsModel>('system_units_states');
    final controller = SettingsController(repository)..start();
    final states = StateController(controller);

    states.set('theme', 'dark');
    states.set('[np]-session', 'private');
    states.set('prefix.one', 1);
    states.set('prefix.two', 2);

    expect(states.get('theme'), 'dark');
    expect(states.get('missing', defaultValue: 42), 42);
    expect(states.store(), contains('theme'));

    states.populate('{"language":"en","count":3}');
    expect(states.get('language'), 'en');
    expect(states.get('count'), 3);

    states.remove('language');
    states.removeByPrefix('prefix.');
    expect(states.get('language'), isNull);
    expect(states.get('prefix.one'), isNull);
    expect(states.get('prefix.two'), isNull);

    controller.dispose();
    await runtime.dispose();
  });
}
