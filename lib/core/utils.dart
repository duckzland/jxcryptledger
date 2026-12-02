import 'package:decimal/decimal.dart';

class Utils {
  Utils._();

  static String formatSmartDecimal(
    Decimal value, {
    int maxDecimals = 6,
    int minDecimals = 0,
    int limitDecimals = 18,
    bool smartDecimal = true,
  }) {
    if (value == Decimal.zero) return "0";

    Decimal dec = value.round(scale: limitDecimals);

    int effectivePrecision = maxDecimals;

    if (value.abs() > Decimal.zero && value.abs() < Decimal.one) {
      String s = dec.toString();
      if (s.contains('.')) {
        String fraction = s.split('.')[1];
        int firstSignificantIndex = fraction.indexOf(RegExp(r'[1-9]'));
        if (firstSignificantIndex != -1) {
          effectivePrecision = firstSignificantIndex + maxDecimals;
        }
      }
    }

    if (effectivePrecision > limitDecimals) {
      effectivePrecision = limitDecimals;
    }

    if (smartDecimal && value.abs() > Decimal.fromInt(100)) {
      effectivePrecision = 4;
    }

    if (smartDecimal && value.abs() > Decimal.fromInt(1000)) {
      effectivePrecision = 2;
    }

    dec = dec.round(scale: effectivePrecision);

    String s = dec.toString();

    if (!s.contains('.')) {
      return s.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    }

    final parts = s.split('.');
    String intPart = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    String fracPart = parts[1];

    fracPart = fracPart.replaceFirst(RegExp(r'0+$'), '');
    if (fracPart.length < minDecimals) {
      fracPart = fracPart.padRight(minDecimals, '0');
    }

    return fracPart.isEmpty ? intPart : '$intPart.$fracPart';
  }

  static String formatSmartDouble(double value, {int maxDecimals = 6, int minDecimals = 0, int limitDecimals = 18, smartDecimal = true}) {
    if (!value.isFinite) {
      if (value.isNaN) return 'NaN';
      return value >= 0 ? '∞' : '-∞';
    }

    Decimal dec = Decimal.parse(value.toStringAsFixed(limitDecimals));
    if (dec == Decimal.zero) return "0";

    int effectivePrecision = maxDecimals;

    if (value.abs() > 0 && value.abs() < 1) {
      String s = dec.toString();
      if (s.contains('.')) {
        String fraction = s.split('.')[1];
        int firstSignificantIndex = fraction.indexOf(RegExp(r'[1-9]'));

        if (firstSignificantIndex != -1) {
          effectivePrecision = firstSignificantIndex + maxDecimals;
        }
      }
    }

    if (effectivePrecision > limitDecimals) {
      effectivePrecision = limitDecimals;
    }

    if (smartDecimal && value.abs() > 100) {
      effectivePrecision = 4;
    }

    if (smartDecimal && value.abs() > 1000) {
      effectivePrecision = 2;
    }

    dec = dec.round(scale: effectivePrecision);

    String s = dec.toString();

    if (!s.contains('.')) {
      return s.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    }

    final parts = s.split('.');
    String intPart = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    String fracPart = parts[1];

    fracPart = fracPart.replaceFirst(RegExp(r'0+$'), '');
    if (fracPart.length < minDecimals) {
      fracPart = fracPart.padRight(minDecimals, '0');
    }

    return fracPart.isEmpty ? intPart : '$intPart.$fracPart';
  }

  static String sanitizeNumber(String input) {
    return input.replaceAll(RegExp(r'[^0-9\+\.\-]'), '');
  }

  static Decimal parseDecimal(String? input, {Decimal? fallback}) {
    if (input == null) return fallback ?? Decimal.zero;

    final sanitized = sanitizeNumber(input.trim());
    if (sanitized.isEmpty) return fallback ?? Decimal.zero;

    try {
      return Decimal.parse(sanitized);
    } catch (_) {
      return fallback ?? Decimal.zero;
    }
  }

  static Decimal parseDecimalFromObject(Object? value, {Decimal? fallback}) {
    if (value is Decimal) return value;
    if (value is String) return parseDecimal(value, fallback: fallback);
    if (value is num) return Decimal.parse(value.toString());
    return fallback ?? Decimal.zero;
  }

  static Decimal sanitizeFractalDecimal(Decimal value, {int maxDecimals = 18}) {
    if (value == Decimal.zero) return Decimal.zero;

    final abs = value.abs();
    var effectivePrecision = maxDecimals;

    if (abs < Decimal.one) {
      final s = value.round(scale: 18).toString();
      final dotIndex = s.indexOf('.');
      if (dotIndex != -1) {
        final firstSignificant = s.indexOf(RegExp(r'[1-9]'), dotIndex + 1);
        if (firstSignificant != -1) {
          effectivePrecision = (firstSignificant - dotIndex - 1) + maxDecimals;
        }
      }
    }

    if (effectivePrecision > 18) {
      effectivePrecision = 18;
    }

    return value.round(scale: effectivePrecision);
  }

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

  static String formatShortCurrency(Decimal val) {
    final abs = val.abs();

    if (abs >= Decimal.fromInt(1000000000000)) {
      return '${val.shift(-12).round(scale: 2)}T';
    }
    if (abs >= Decimal.fromInt(1000000000)) {
      return '${val.shift(-9).round(scale: 2)}B';
    }
    if (abs >= Decimal.fromInt(1000000)) {
      return '${val.shift(-6).round(scale: 2)}M';
    }
    if (abs >= Decimal.fromInt(1000)) {
      return '${val.shift(-3).round(scale: 2)}K';
    }

    return val.round(scale: 2).toString();
  }
}
