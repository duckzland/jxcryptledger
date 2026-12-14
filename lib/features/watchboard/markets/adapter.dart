import 'package:hive_ce/hive_ce.dart';

import '../../../core/decimal.dart';
import '../../../core/extensions/decimals.dart';
import '../../../core/mode.dart';
import 'model.dart';

class MarketsAdapter extends TypeAdapter<MarketsModel> {
  @override
  final int typeId = 9;

  @override
  MarketsModel read(BinaryReader reader) {
    final String tid;
    final String name;
    final String symbol;
    final int rank;
    final bool isInfinite;
    final CoreDecimal totalSupply;
    final CoreDecimal maxSupply;
    final CoreDecimal price;
    final CoreDecimal volume24h;
    final CoreDecimal volumeChange24h;
    final CoreDecimal percent1h;
    final CoreDecimal percent24h;
    final CoreDecimal percent7d;
    final CoreDecimal percent30d;
    final CoreDecimal percent60d;
    final CoreDecimal percent90d;
    final CoreDecimal marketCap;
    final CoreDecimal dominance;
    final Map<String, dynamic> meta;

    switch (CoreMode.dbVersion) {
      case "v1.1.0":
        tid = reader.readString();
        name = reader.readString();
        symbol = reader.readString();
        rank = reader.readInt();
        isInfinite = reader.readBool();
        totalSupply = CoreDecimal.parse(reader.readDouble().toString());
        maxSupply = CoreDecimal.parse(reader.readDouble().toString());
        price = CoreDecimal.parse(reader.readDouble().toString());
        volume24h = CoreDecimal.parse(reader.readDouble().toString());
        volumeChange24h = CoreDecimal.parse(reader.readDouble().toString());
        percent1h = CoreDecimal.parse(reader.readDouble().toString());
        percent24h = CoreDecimal.parse(reader.readDouble().toString());
        percent7d = CoreDecimal.parse(reader.readDouble().toString());
        percent30d = CoreDecimal.parse(reader.readDouble().toString());
        percent60d = CoreDecimal.parse(reader.readDouble().toString());
        percent90d = CoreDecimal.parse(reader.readDouble().toString());
        marketCap = CoreDecimal.parse(reader.readDouble().toString());
        dominance = CoreDecimal.parse(reader.readDouble().toString());
        meta = Map<String, dynamic>.from(reader.readMap());
        break;

      default:
        tid = reader.readString();
        name = reader.readString();
        symbol = reader.readString();
        rank = reader.readInt();
        isInfinite = reader.readBool();
        totalSupply = reader.readCoreDecimal();
        maxSupply = reader.readCoreDecimal();
        price = reader.readCoreDecimal();
        volume24h = reader.readCoreDecimal();
        volumeChange24h = reader.readCoreDecimal();
        percent1h = reader.readCoreDecimal();
        percent24h = reader.readCoreDecimal();
        percent7d = reader.readCoreDecimal();
        percent30d = reader.readCoreDecimal();
        percent60d = reader.readCoreDecimal();
        percent90d = reader.readCoreDecimal();
        marketCap = reader.readCoreDecimal();
        dominance = reader.readCoreDecimal();
        meta = Map<String, dynamic>.from(reader.readMap());
        break;
    }

    return MarketsModel(
      tid: tid,
      name: name,
      symbol: symbol,
      rank: rank,
      isInfinite: isInfinite,
      totalSupply: totalSupply,
      maxSupply: maxSupply,
      price: price,
      volume24h: volume24h,
      volumeChange24h: volumeChange24h,
      percent1h: percent1h,
      percent24h: percent24h,
      percent7d: percent7d,
      percent30d: percent30d,
      percent60d: percent60d,
      percent90d: percent90d,
      marketCap: marketCap,
      dominance: dominance,
      meta: meta,
    );
  }

  @override
  void write(BinaryWriter writer, MarketsModel obj) {
    writer.writeString(obj.tid);
    writer.writeString(obj.name);
    writer.writeString(obj.symbol);
    writer.writeInt(obj.rank);
    writer.writeBool(obj.isInfinite);
    writer.writeCoreDecimal(obj.totalSupply ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.maxSupply ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.price ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.volume24h ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.volumeChange24h ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.percent1h ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.percent24h ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.percent7d ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.percent30d ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.percent60d ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.percent90d ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.marketCap ?? CoreDecimal.zero);
    writer.writeCoreDecimal(obj.dominance ?? CoreDecimal.zero);
    writer.writeMap(obj.meta);
  }
}
