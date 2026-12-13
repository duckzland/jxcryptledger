import 'dart:ffi';
import 'dart:typed_data';

import 'package:boring/boring.dart' as bssl;
import 'package:ffi/ffi.dart';
import 'package:hive_ce/hive.dart';

import 'scratch.dart';

class CoreCipherAes extends HiveAesCipher {
  static const int _ivLen = 16;
  static const int _blockSize = 16;

  final Uint8List _key;
  late final Pointer<bssl.EVP_CIPHER> _cipher;
  late final Pointer<bssl.EVP_CIPHER_CTX> _ctx;
  late final Pointer<Uint8> _keyPtr;
  late final Pointer<Uint8> _ivPtr;
  late final Uint8List _ivView;
  late final Pointer<Int> _outLenPtr;
  late final Pointer<Int> _finalLenPtr;
  final CoreCipherScratch _scratch = CoreCipherScratch();

  CoreCipherAes(super.key) : _key = Uint8List.fromList(key) {
    _cipher = switch (_key.length) {
      16 => bssl.EVP_aes_128_cbc(),
      24 => bssl.EVP_aes_192_cbc(),
      32 => bssl.EVP_aes_256_cbc(),
      _ => throw ArgumentError('The encryption key has to be a 128, 192 or 256 bit (16, 24 or 32 byte) key.'),
    };

    _ctx = bssl.EVP_CIPHER_CTX_new();
    if (_ctx == nullptr) throw StateError('Failed to allocate EVP_CIPHER_CTX');

    _keyPtr = calloc<Uint8>(_key.length);
    _keyPtr.asTypedList(_key.length).setAll(0, _key);
    _ivPtr = calloc<Uint8>(_ivLen);
    _ivView = _ivPtr.asTypedList(_ivLen);
    _outLenPtr = calloc<Int>();
    _finalLenPtr = calloc<Int>();

    _scratch.ensure(65536, 65536 + _blockSize);
  }

  void dispose() {
    bssl.EVP_CIPHER_CTX_free(_ctx);
    calloc.free(_keyPtr);
    calloc.free(_ivPtr);
    calloc.free(_outLenPtr);
    calloc.free(_finalLenPtr);
    _scratch.dispose();
  }

  @override
  int encrypt(Uint8List inp, int inpOff, int inpLength, Uint8List out, int outOff) {
    if (inpLength < 0 || inpOff < 0 || inpOff + inpLength > inp.length) {
      throw RangeError('Invalid input slice bounds for encryption');
    }
    final maxOut = ((inpLength ~/ _blockSize) + 1) * _blockSize;
    if (outOff < 0 || outOff + _ivLen + maxOut > out.length) {
      throw RangeError('Output buffer too small for encrypted payload');
    }

    _scratch.ensure(inpLength > 0 ? inpLength : 1, maxOut);

    if (bssl.RAND_bytes(_ivPtr, _ivLen) != 1) {
      throw StateError('BoringSSL RAND_bytes failed');
    }
    if (inpLength > 0) {
      _scratch.inView.setRange(0, inpLength, inp, inpOff);
    }

    if (bssl.EVP_EncryptInit_ex(_ctx, _cipher, nullptr, _keyPtr, _ivPtr) != 1) {
      throw StateError('BoringSSL EVP_EncryptInit_ex failed');
    }
    if (inpLength > 0 && bssl.EVP_EncryptUpdate(_ctx, _scratch.outPtr, _outLenPtr, _scratch.inPtr, inpLength) != 1) {
      throw StateError('BoringSSL EVP_EncryptUpdate failed');
    }
    if (bssl.EVP_EncryptFinal_ex(_ctx, _scratch.outPtr + _outLenPtr.value, _finalLenPtr) != 1) {
      throw StateError('BoringSSL EVP_EncryptFinal_ex failed');
    }

    final cipherLen = _outLenPtr.value + _finalLenPtr.value;
    out.setRange(outOff, outOff + _ivLen, _ivView);
    out.setRange(outOff + _ivLen, outOff + _ivLen + cipherLen, _scratch.outView);
    return _ivLen + cipherLen;
  }

  @override
  int decrypt(Uint8List inp, int inpOff, int inpLength, Uint8List out, int outOff) {
    if (inpLength < 0 || inpOff < 0 || inpOff + inpLength > inp.length) {
      throw RangeError('Invalid input slice bounds for decryption');
    }
    final cipherLen = inpLength - _ivLen;
    if (cipherLen < _blockSize || cipherLen % _blockSize != 0) {
      throw StateError('Corrupted ciphertext: invalid length ($inpLength bytes)');
    }
    if (outOff < 0 || outOff + cipherLen > out.length) {
      throw RangeError('Output buffer too small for decrypted payload');
    }

    _scratch.ensure(cipherLen, cipherLen);

    _ivView.setRange(0, _ivLen, inp, inpOff);
    _scratch.inView.setRange(0, cipherLen, inp, inpOff + _ivLen);

    if (bssl.EVP_DecryptInit_ex(_ctx, _cipher, nullptr, _keyPtr, _ivPtr) != 1) {
      throw StateError('BoringSSL EVP_DecryptInit_ex failed');
    }
    if (bssl.EVP_DecryptUpdate(_ctx, _scratch.outPtr, _outLenPtr, _scratch.inPtr, cipherLen) != 1) {
      throw StateError('BoringSSL EVP_DecryptUpdate failed');
    }
    if (bssl.EVP_DecryptFinal_ex(_ctx, _scratch.outPtr + _outLenPtr.value, _finalLenPtr) != 1) {
      throw StateError('BoringSSL EVP_DecryptFinal_ex failed (bad key or corrupt padding)');
    }

    final plainLen = _outLenPtr.value + _finalLenPtr.value;
    out.setRange(outOff, outOff + plainLen, _scratch.outView);
    return plainLen;
  }
}
