import 'package:hive_ce/hive.dart';

import '../decimal.dart';

extension CoreExtensionsCoreDecimalReader on BinaryReader {
  CoreDecimal readCoreDecimal() {
    final String rawStr = readString();
    return CoreDecimal.tryParse(rawStr) ?? CoreDecimal.zero;
  }
}

extension CoreExtensionsCoreDecimalWriter on BinaryWriter {
  void writeCoreDecimal(CoreDecimal value) {
    writeString(value.sign == 0 ? '0' : value.toString());
  }
}

extension CoreExtensionsCoreDecimalObject on Object? {
  CoreDecimal? toDecimal() {
    final self = this;
    if (self == null) return null;
    if (self is CoreDecimal) return self;
    if (self is int) return CoreDecimal.fromInt(self);
    if (self is double) {
      return self.isFinite ? CoreDecimal.fromDouble(self) : CoreDecimal.zero;
    }
    if (self is String) {
      return CoreDecimal.tryParse(self, fallback: CoreDecimal.zero);
    }
    return null;
  }
}
