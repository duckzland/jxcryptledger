import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:jxledger/app/constants.dart';
import 'package:jxledger/core/log.dart';
import 'package:jxledger/core/env.dart';
import 'package:jxledger/system/settings/keys.dart';

final env = CoreEnv.load();
final Random _secureRandom = Random.secure();

Future<String> encryptValue(String plainText, Uint8List keyBytes) async {
  final algorithm = AesGcm.with256bits();
  final secretKey = SecretKey(keyBytes);
  final nonce = Uint8List.fromList(List<int>.generate(12, (_) => _secureRandom.nextInt(256)));

  final secretBox = await algorithm.encrypt(utf8.encode(plainText), secretKey: secretKey, nonce: nonce);

  final combined = Uint8List(nonce.length + secretBox.cipherText.length + secretBox.mac.bytes.length)
    ..setAll(0, nonce)
    ..setAll(nonce.length, secretBox.cipherText)
    ..setAll(nonce.length + secretBox.cipherText.length, secretBox.mac.bytes);

  return base64Encode(combined);
}

String requireEnv(String key) {
  final v = CoreEnv.get(key);
  if (v.isEmpty) {
    throw Exception("$key not set in .env");
  }
  return v.replaceAll('\uFEFF', '').trim();
}

Future<Uint8List> derivePasswordKey(String password, String salt) async {
  final pbkdf2 = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 100000, bits: 256);

  final secretKey = await pbkdf2.deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: utf8.encode(salt));

  return Uint8List.fromList(await secretKey.extractBytes());
}

Future<void> main() async {
  final rootEnvPath = Platform.script.resolve('../.env').toFilePath();
  CoreEnv.load(path: rootEnvPath);

  final dir = requireEnv('APP_DATA_DIR');
  final password = requireEnv('APP_DB_PASSWORD');

  logln("Initializing Hives...", "TOOLS");
  Hive.init(dir);

  logln("Wiping old boxes...", "TOOLS");
  final boxes = ['settings_box'];

  for (final box in boxes) {
    try {
      await Hive.deleteBoxFromDisk(box);
      logln("Deleted: $box", "TOOLS");
    } catch (e) {
      logln("Failed to delete $box: $e", "TOOLS");
    }
  }

  logln("Preparing for encryption using salt: $appSalt", "TOOLS");

  final key = await derivePasswordKey(password, appSalt);
  final cipher = HiveAesCipher(key);

  logln("Seeding settings...", "TOOLS");
  final settingsBox = await Hive.openBox<dynamic>('settings_box', encryptionCipher: cipher, crashRecovery: false);
  final encryptedMarker = await encryptValue("initialized", key);
  await settingsBox.put(SettingKey.vaultInitialized.id, encryptedMarker);

  logln("Vault seeded successfully.", "TOOLS");
  await Hive.close();
  exit(0);
}
