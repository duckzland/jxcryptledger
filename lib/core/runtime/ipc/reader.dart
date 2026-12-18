import 'package:hive_ce/hive_ce.dart';

import '../../../ipc/protocol/reader.dart';
import '../../decimal.dart';

class CoreRuntimeIpcReader extends IpcReader {
  CoreRuntimeIpcReader(super.bytes);

  @override
  dynamic read([int? typeId, TypeAdapter? adapter]) {
    if (adapter != null && typeId == null) {
      return adapter.read(this);
    }

    final int resolvedTypeId = typeId ?? readByte();

    if (adapter != null && resolvedTypeId == adapter.typeId) {
      return adapter.read(this);
    }

    switch (resolvedTypeId) {
      case 10:
        final String rawStr = readString();
        return CoreDecimal.tryParse(rawStr) ?? CoreDecimal.zero;
      default:
        return super.read(resolvedTypeId, adapter);
    }
  }
}
