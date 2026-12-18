import 'package:hive_ce/hive_ce.dart';

import '../../../ipc/protocol/writer.dart';
import '../../decimal.dart';

class CoreRuntimeIpcWriter extends IpcWriter {
  @override
  void write<T>(T value, {bool withTypeId = true, TypeAdapter? adapter}) {
    if (adapter == null && value is CoreDecimal) {
      if (withTypeId) writeByte(10);
      writeString(value.toString());
      return;
    }

    super.write<T>(value, withTypeId: withTypeId, adapter: adapter);
  }
}
