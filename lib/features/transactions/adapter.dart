import 'package:hive_ce/hive_ce.dart';

import '../../core/decimal.dart';
import '../../core/extensions/decimals.dart';
import '../../core/mode.dart';
import '../../core/utils.dart';
import 'model.dart';

class TransactionsAdapter extends TypeAdapter<TransactionsModel> {
  @override
  final int typeId = 1;

  @override
  TransactionsModel read(BinaryReader reader) {
    final String tid;
    final String rid;
    final String pid;
    final CoreDecimal srAmount;
    final int srId;
    final CoreDecimal rrAmount;
    final int rrId;
    final CoreDecimal balance;
    final int status;
    final bool closable;
    final int timestamp;
    final Map<String, dynamic> meta;

    switch (CoreMode.dbVersion) {
      case "v1.1.0":
        tid = reader.readString();
        rid = reader.readString();
        pid = reader.readString();
        srAmount = CoreDecimal.parse(reader.readDouble().toString());
        srId = reader.readInt();
        rrAmount = CoreDecimal.parse(reader.readDouble().toString());
        rrId = reader.readInt();
        balance = CoreDecimal.parse(reader.readDouble().toString());
        status = reader.readInt();
        closable = reader.readBool();
        timestamp = reader.readInt();
        meta = Map<String, dynamic>.from(reader.readMap());
        break;

      default:
        tid = reader.readString();
        rid = reader.readString();
        pid = reader.readString();
        srAmount = reader.readCoreDecimal();
        srId = reader.readInt();
        rrAmount = reader.readCoreDecimal();
        rrId = reader.readInt();
        balance = reader.readCoreDecimal();
        status = reader.readInt();
        closable = reader.readBool();
        timestamp = reader.readInt();
        meta = Map<String, dynamic>.from(reader.readMap());
        break;
    }

    return TransactionsModel(
      tid: tid,
      rid: rid,
      pid: pid,
      srAmount: CoreUtils.sanitizeFractalDecimal(srAmount),
      srId: srId,
      rrAmount: CoreUtils.sanitizeFractalDecimal(rrAmount),
      rrId: rrId,
      balance: CoreUtils.sanitizeFractalDecimal(balance),
      status: status,
      closable: closable,
      timestamp: timestamp,
      meta: meta,
    );
  }

  @override
  void write(BinaryWriter writer, TransactionsModel obj) {
    writer.writeString(obj.tid);
    writer.writeString(obj.rid);
    writer.writeString(obj.pid);
    writer.writeCoreDecimal(CoreUtils.sanitizeFractalDecimal(obj.srAmount));
    writer.writeInt(obj.srId);
    writer.writeCoreDecimal(CoreUtils.sanitizeFractalDecimal(obj.rrAmount));
    writer.writeInt(obj.rrId);
    writer.writeCoreDecimal(CoreUtils.sanitizeFractalDecimal(obj.balance));
    writer.writeInt(obj.status);
    writer.writeBool(obj.closable);
    writer.writeInt(obj.timestamp);
    writer.writeMap(obj.meta);
  }
}
