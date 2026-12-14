import 'decimal.dart';

class CoreUtils {
  CoreUtils._();

  static String formatSmartDecimal(
    CoreDecimal value, {
    int maxCoreDecimals = 6,
    int minCoreDecimals = 0,
    int limitCoreDecimals = 18,
    bool smartCoreDecimal = true,
  }) {
    if (value.sign == 0) {
      return minCoreDecimals > 0 ? '0.${'0' * minCoreDecimals}' : '0';
    }

    final dec = value.round(scale: limitCoreDecimals);
    final absVal = dec.abs();
    var effectivePrecision = maxCoreDecimals;

    if (absVal < CoreDecimal.one) {
      final s = dec.toString();
      final dotIdx = s.indexOf('.');
      if (dotIdx != -1) {
        final firstSignificant = s.indexOf(RegExp(r'[1-9]'), dotIdx + 1);
        if (firstSignificant != -1) {
          effectivePrecision = (firstSignificant - dotIdx - 1) + maxCoreDecimals;
        }
      }
    } else if (smartCoreDecimal) {
      if (absVal > CoreDecimal.fromInt(1000)) {
        effectivePrecision = 2;
      } else if (absVal > CoreDecimal.fromInt(100)) {
        effectivePrecision = 4;
      }
    }

    if (effectivePrecision > limitCoreDecimals) {
      effectivePrecision = limitCoreDecimals;
    }

    final fixed = dec.toStringAsFixed(effectivePrecision);
    final parts = fixed.split('.');
    final intPart = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

    if (parts.length == 1) {
      return minCoreDecimals > 0 ? '$intPart.${'0' * minCoreDecimals}' : intPart;
    }

    var fracPart = parts[1];
    while (fracPart.length > minCoreDecimals && fracPart.endsWith('0')) {
      fracPart = fracPart.substring(0, fracPart.length - 1);
    }

    return fracPart.isEmpty ? intPart : '$intPart.$fracPart';
  }

  static String sanitizeNumber(String input) {
    return input.replaceAll(RegExp(r'[^0-9\+\.\-]'), '');
  }

  static CoreDecimal parseDecimal(String? input, {CoreDecimal? fallback}) {
    if (input == null) return fallback ?? CoreDecimal.zero;

    final trimmed = input.trim();
    if (trimmed.isEmpty) return fallback ?? CoreDecimal.zero;

    final direct = CoreDecimal.tryParse(trimmed);
    if (direct != null) return direct;

    final sanitized = sanitizeNumber(trimmed);
    if (sanitized.isEmpty) return fallback ?? CoreDecimal.zero;

    return CoreDecimal.tryParse(sanitized) ?? fallback ?? CoreDecimal.zero;
  }

  static CoreDecimal sanitizeFractalDecimal(CoreDecimal value, {int maxCoreDecimals = 18}) {
    if (value.sign == 0) return CoreDecimal.zero;
    if (maxCoreDecimals >= 18) return value.round(scale: 18);

    final abs = value.abs();
    var effectivePrecision = maxCoreDecimals;

    if (abs < CoreDecimal.one) {
      final s = value.round(scale: 18).toString();
      final dotIndex = s.indexOf('.');
      if (dotIndex != -1) {
        final firstSignificant = s.indexOf(RegExp(r'[1-9]'), dotIndex + 1);
        if (firstSignificant != -1) {
          effectivePrecision = (firstSignificant - dotIndex - 1) + maxCoreDecimals;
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

  static String formatShortCurrency(CoreDecimal val) {
    final abs = val.abs();

    if (abs >= CoreDecimal.fromInt(1000000000000)) {
      return '${val.shift(-12).round(scale: 2)}T';
    }
    if (abs >= CoreDecimal.fromInt(1000000000)) {
      return '${val.shift(-9).round(scale: 2)}B';
    }
    if (abs >= CoreDecimal.fromInt(1000000)) {
      return '${val.shift(-6).round(scale: 2)}M';
    }
    if (abs >= CoreDecimal.fromInt(1000)) {
      return '${val.shift(-3).round(scale: 2)}K';
    }

    return val.round(scale: 2).toString();
  }
}
