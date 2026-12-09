import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:webcrypto/webcrypto.dart';
import 'package:dotenv/dotenv.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:jxledger/core/log.dart';
import 'package:jxledger/system/settings/keys.dart';

final env = DotEnv()..load();
final Random _secureRandom = Random.secure();

Future<String> encryptValue(String plainText, Uint8List keyBytes) async {
  final aesKey = await AesGcmSecretKey.importRawKey(keyBytes);
  final nonce = Uint8List.fromList(List<int>.generate(12, (_) => _secureRandom.nextInt(256)));

  // BoringSSL appends the 16-byte GCM tag directly after the ciphertext
  final cipherWithTag = await aesKey.encryptBytes(utf8.encode(plainText), nonce);

  final combined = Uint8List(nonce.length + cipherWithTag.length)
    ..setAll(0, nonce)
    ..setAll(nonce.length, cipherWithTag);

  return base64Encode(combined);
}

String requireEnv(String key) {
  final v = env[key];
  if (v == null || v.isEmpty) {
    throw Exception("$key not set in .env");
  }
  return v.replaceAll('\uFEFF', '').trim();
}

Future<Uint8List> derivePasswordKey(String password, String salt) async {
  final pbkdf2Key = await Pbkdf2SecretKey.importRawKey(utf8.encode(password));

  return await pbkdf2Key.deriveBits(256, Hash.sha256, utf8.encode(salt), 100000);
}

Future<void> main() async {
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

  String salt = '7f8a2c1e9d3b4f5a6b8b9c0d1e2f3a4b5c6d7e8f9a7c8d9e0f1a2b3c4d5e6f7a';

  logln("Preparing for encryption using salt: $salt", "TOOLS");

  final key = await derivePasswordKey(password, salt);
  final cipher = HiveAesCipher(key);

  logln("Seeding settings...", "TOOLS");
  final settingsBox = await Hive.openBox<dynamic>('settings_box', encryptionCipher: cipher, crashRecovery: false);
  final encryptedMarker = await encryptValue("initialized", key);
  await settingsBox.put(SettingKey.vaultInitialized.id, encryptedMarker);

  logln("Vault seeded successfully.", "TOOLS");
  await Hive.close();
  exit(0);
}
