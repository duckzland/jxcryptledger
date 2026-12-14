import 'package:hive_ce/hive.dart';

import '../decimal.dart';
import '../utils.dart';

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
      final parsed = CoreDecimal.tryParse(self);
      if (parsed != null) return parsed;
      final sanitized = CoreUtils.sanitizeNumber(self);
      if (sanitized.isEmpty) return CoreDecimal.zero;
      return CoreDecimal.tryParse(sanitized) ?? CoreDecimal.zero;
    }
    return null;
  }
}
