import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

class CoreCipherScratch {
  Pointer<Uint8> inPtr = nullptr;
  Uint8List inView = Uint8List(0);
  int inCap = 0;

  Pointer<Uint8> outPtr = nullptr;
  Uint8List outView = Uint8List(0);
  int outCap = 0;

  void ensure(int neededIn, int neededOut) {
    if (neededIn > inCap) {
      if (inPtr != nullptr) calloc.free(inPtr);
      inCap = neededIn * 2;
      inPtr = calloc<Uint8>(inCap);
      inView = inPtr.asTypedList(inCap);
    }
    if (neededOut > outCap) {
      if (outPtr != nullptr) calloc.free(outPtr);
      outCap = neededOut * 2;
      outPtr = calloc<Uint8>(outCap);
      outView = outPtr.asTypedList(outCap);
    }
  }

  void dispose() {
    if (inPtr != nullptr) calloc.free(inPtr);
    if (outPtr != nullptr) calloc.free(outPtr);
  }
}
