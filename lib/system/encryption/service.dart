import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:webcrypto/webcrypto.dart';

import '../../app/constants.dart';
import '../../core/log.dart';

class SystemEncryptionService {
  SystemEncryptionService._();

  static final SystemEncryptionService instance = SystemEncryptionService._();

  AesGcmSecretKey? _aesKey;
  Uint8List? _rawKeyBytes;
  final Random _secureRandom = Random.secure();

  Future<void> loadKey(List<int> keyBytes) async {
    final bytes = Uint8List.fromList(keyBytes);
    _aesKey = await AesGcmSecretKey.importRawKey(bytes);
    _rawKeyBytes = bytes;
  }

  Future<String> encrypt(String plainText) async {
    if (_aesKey == null) {
      throw Exception('Encryption key not initialized');
    }

    final iv = Uint8List.fromList(List<int>.generate(12, (_) => _secureRandom.nextInt(256)));

    // BoringSSL returns ciphertext + 16-byte GCM tag appended at the end
    final cipherWithTag = await _aesKey!.encryptBytes(utf8.encode(plainText), iv);

    final combined = Uint8List(iv.length + cipherWithTag.length)
      ..setAll(0, iv)
      ..setAll(iv.length, cipherWithTag);

    return base64Encode(combined);
  }

  Future<String> decrypt(String encryptedBase64) async {
    if (_aesKey == null) {
      throw Exception('Encryption key not initialized');
    }

    final data = base64Decode(encryptedBase64);
    const ivLength = 12;

    final iv = data.sublist(0, ivLength);
    final cipherWithTag = data.sublist(ivLength);

    final decrypted = await _aesKey!.decryptBytes(cipherWithTag, iv);
    return utf8.decode(decrypted);
  }

  Future<Uint8List> loadPasswordKey(String password) async {
    final String saltValue = dotenv.get('APP_SALT', fallback: appSalt);
    logln("saltvalue: $saltValue", "SYSTEM");

    final pbkdf2Key = await Pbkdf2SecretKey.importRawKey(utf8.encode(password));

    final derivedBytes = await pbkdf2Key.deriveBits(256, Hash.sha256, utf8.encode(saltValue), 100000);

    await loadKey(derivedBytes);
    return derivedBytes;
  }

  Future<Uint8List> getRawKeyBytes() async {
    if (_rawKeyBytes == null) {
      throw Exception('Encryption key not initialized in memory.');
    }
    return Uint8List.fromList(_rawKeyBytes!);
  }

  bool isUnlocked() {
    return _aesKey != null;
  }
}
