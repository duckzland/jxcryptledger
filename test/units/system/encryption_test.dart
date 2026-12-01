import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/system/encryption/service.dart';

import '../../support/performance.dart';

void main() {
  test('AES-GCM encryption round-trips with a loaded key', () async {
    final encryption = SystemEncryptionService.instance;
    await encryption.loadKey(List<int>.generate(32, (index) => index));

    final encrypted = await encryption.encrypt('initialized');
    expect(encrypted, isNotEmpty);
    expect(await encryption.decrypt(encrypted), 'initialized');
  });

  test('password derivation returns a 32-byte key and unlock state', () async {
    dotenv.loadFromString(envString: 'APP_SALT=system-test-salt');
    final encryption = SystemEncryptionService.instance;

    final key = await encryption.loadPasswordKey('correct horse battery staple');
    expect(key, hasLength(32));
    expect(encryption.isUnlocked(), isTrue);
    expect(await encryption.getRawKeyBytes(), hasLength(32));

    final encrypted = await encryption.encrypt('initialized');
    expect(await encryption.decrypt(encrypted), 'initialized');
  });

  test('Performance Reports', () async {
    final encryption = SystemEncryptionService.instance;
    await encryption.loadKey(List<int>.generate(32, (index) => index));
    final encrypted = await encryption.encrypt('initialized');

    reportPerformance('System AES-GCM encryption', [
      measure('loading key', () => encryption.loadKey(List<int>.generate(32, (index) => index)), warmups: 20, repetitions: 200),
      measure('encryption', () async => await encryption.encrypt('initialized'), warmups: 20, repetitions: 200),
      measure('decryption', () async => await encryption.decrypt(encrypted), warmups: 20, repetitions: 200),
    ]);
  });
}
