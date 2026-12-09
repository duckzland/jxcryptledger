import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:webcrypto/webcrypto.dart';

class IpcCrypto {
  static const int _keyLength = 32; // 256 bits
  static const int _nonceLength = 12; // 96-bit GCM IV
  static const int _macLength = 16; // 128-bit GCM tag

  Uint8List? _rawKeyBytes;
  AesGcmSecretKey? _aesKey;
  bool _keyDirty = false;
  final Random _secureRandom = Random.secure();

  IpcCrypto({dynamic key}) {
    if (key != null) {
      setSessionKey(key);
    }
  }

  static Uint8List createSessionKey(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rand = Random.secure();
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = chars.codeUnitAt(rand.nextInt(chars.length));
    }
    return bytes;
  }

  void setSessionKey(dynamic key) {
    if (key is Uint8List) {
      _rawKeyBytes = Uint8List.fromList(key);
    } else if (key is String) {
      _rawKeyBytes = Uint8List.fromList(utf8.encode(key));
    } else {
      throw ArgumentError("Session key must be a String or a Uint8List.");
    }
    _keyDirty = true;
  }

  void clearSessionKey() {
    _rawKeyBytes?.fillRange(0, _rawKeyBytes!.length, 0);
    _rawKeyBytes = null;
    _aesKey = null;
    _keyDirty = false;
  }

  bool get hasActiveKey => _rawKeyBytes != null;

  Future<AesGcmSecretKey> _resolveKey() async {
    final rawBytes = _rawKeyBytes;
    if (rawBytes == null) {
      throw StateError("[Crypto] Cannot process data payload without an active session key context.");
    }
    if (!_keyDirty && _aesKey != null) {
      return _aesKey!;
    }

    // Normalize non-32-byte keys with BoringSSL SHA-256 (32 bytes)
    final normalized = rawBytes.length == _keyLength ? rawBytes : await Hash.sha256.digestBytes(rawBytes);

    final key = await AesGcmSecretKey.importRawKey(normalized);
    _aesKey = key;
    _keyDirty = false;
    return key;
  }

  Future<Uint8List> encrypt(Uint8List plainBytes) async {
    if (_rawKeyBytes == null) {
      throw StateError("[Crypto] Cannot encrypt data payload without an active session key context.");
    }

    final key = await _resolveKey();
    final nonce = Uint8List.fromList(List<int>.generate(_nonceLength, (_) => _secureRandom.nextInt(256)));

    final cipherWithTag = await key.encryptBytes(plainBytes, nonce);

    final out = Uint8List(_nonceLength + cipherWithTag.length);
    out.setAll(0, nonce);
    out.setAll(_nonceLength, cipherWithTag);
    return out;
  }

  Future<Uint8List> decrypt(Uint8List encryptedBytes) async {
    if (_rawKeyBytes == null) {
      throw StateError("[Crypto] Cannot decrypt data payload without an active session key context.");
    }

    final key = await _resolveKey();
    if (encryptedBytes.length < _nonceLength + _macLength) {
      throw ArgumentError("[Crypto] Decryption validation failed. Payload too short.");
    }

    try {
      final nonce = Uint8List.sublistView(encryptedBytes, 0, _nonceLength);
      final cipherWithTag = Uint8List.sublistView(encryptedBytes, _nonceLength);

      return await key.decryptBytes(cipherWithTag, nonce);
    } catch (e) {
      throw ArgumentError("[Crypto] Decryption validation failed. Data payload has been tampered with or corrupted: $e");
    }
  }
}
