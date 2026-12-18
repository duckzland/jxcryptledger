import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import '../abstracts/adapters.dart';
import '../status/op.dart';
import '../status/unlock.dart';

import 'writer.dart';
import 'reader.dart';

class IpcConverter {
  final IpcAdapters adapters;
  final IpcReaderFactory reader;
  final IpcWriterFactory writer;

  IpcConverter({required this.adapters, this.reader = IpcReader.new, this.writer = IpcWriter.new});

  Future<Uint8List?> toBytes(int op, String action, dynamic payload) async {
    final opName = IpcStatusOp.getName(op);
    switch (opName) {
      case "put":
        return _modelToBytes(action, payload);

      case "replace":
      case "multiPut":
        return (payload.length > 5000) ? Isolate.run(() => _modelToBatchBytes(action, payload)) : _modelToBatchBytes(action, payload);

      case "unlock":
        return payload;

      case "broadcast":
        return utf8.encode(payload);

      default:
        if (payload is List) return utf8.encode(jsonEncode(payload));
        if (payload is String) return utf8.encode(payload);
        return null;
    }
  }

  Future<dynamic> fromBytes(int op, String action, dynamic bytes) async {
    final opName = IpcStatusOp.getName(op);
    switch (opName) {
      case "put":
        if (bytes.isNotEmpty) {
          return _bytesToModel(action, bytes);
        }

      case "multiDelete":
        if (bytes.isEmpty) {
          return <dynamic>[];
        }
        return List<dynamic>.from(jsonDecode(utf8.decode(bytes)));

      case "multiPut":
      case "replace":
      case "extract":
        if (bytes.isNotEmpty) {
          return (bytes.length > 524288) ? Isolate.run(() => _bytesToBatchModels(action, bytes)) : _bytesToBatchModels(action, bytes);
        }

      case "clear":
        if (bytes.isEmpty || bytes.length < 4) {
          return 0;
        }
        return ByteData.sublistView(bytes).getInt32(0, Endian.big);

      case "unlock":
        if (bytes.isNotEmpty) {
          final status = IpcStatusUnlock.fromValue(bytes.first);
          if (status.isUnlocked()) {
            return bytes.sublist(1);
          }
        }

        return null;

      case "broadcast":
        return utf8.decode(bytes);

      default:
        return null;
    }
  }

  Uint8List _modelToBytes(String action, dynamic payload) {
    final writer = this.writer();
    final adapter = adapters.get(action);
    adapter.write(writer, payload);
    return writer.toBytes();
  }

  Uint8List _modelToBatchBytes(String action, dynamic payload) {
    final writer = this.writer();
    final adapter = adapters.get(action);
    writer.writeInt(payload.length);
    for (final value in payload) {
      adapter.write(writer, value);
    }
    return writer.toBytes();
  }

  dynamic _bytesToModel(String action, dynamic bytes) {
    final adapter = adapters.get(action);
    final reader = this.reader(bytes);
    return reader.read(null, adapter);
  }

  dynamic _bytesToBatchModels(String action, dynamic bytes) {
    List<dynamic> results = [];
    final reader = this.reader(bytes);
    final int count = reader.readInt();
    final adapter = adapters.get(action);

    for (var i = 0; i < count; i++) {
      final dynamic decodedItem = reader.read(null, adapter);
      results.add(decodedItem);
    }
    return results;
  }
}
