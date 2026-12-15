import 'decimal.dart';

class CoreUtils {
  CoreUtils._();

  static final _trillion = CoreDecimal.fromInt(1000000000000);
  static final _billion = CoreDecimal.fromInt(1000000000);
  static final _million = CoreDecimal.fromInt(1000000);
  static final _thousand = CoreDecimal.fromInt(1000);

  static int dateToTimestamp(DateTime? date) {
    final now = DateTime.now();
    final base = date ?? now;
    return DateTime(
      base.year,
      base.month,
      base.day,
      now.hour,
      now.minute,
      now.second,
      now.millisecond,
      now.microsecond,
    ).microsecondsSinceEpoch;
  }

  static String timestampToFormattedDate(int timestamp) {
    final date = DateTime.fromMicrosecondsSinceEpoch(sanitizeTimestamp(timestamp), isUtc: true).toLocal();

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  static int sanitizeTimestamp(int timestamp) {
    if (timestamp < 10000000000) {
      return timestamp * 1000000;
    }

    if (timestamp < 100000000000000) {
      return timestamp * 1000;
    }

    return timestamp;
  }

  static String formatShortCurrency(CoreDecimal val) {
    final abs = val.abs();

    if (abs >= _trillion) {
      return '${val.shift(-12).round(scale: 2)}T';
    }
    if (abs >= _billion) {
      return '${val.shift(-9).round(scale: 2)}B';
    }
    if (abs >= _million) {
      return '${val.shift(-6).round(scale: 2)}M';
    }
    if (abs >= _thousand) {
      return '${val.shift(-3).round(scale: 2)}K';
    }

    return val.round(scale: 2).toString();
  }
}
