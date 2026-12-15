import 'decimal.dart';

class CoreUtils {
  CoreUtils._();

  static final _nonNumericRegex = RegExp(r'[^0-9\+\.\-]');
  static final _nonZeroDigitRegex = RegExp(r'[1-9]');
  static final _thousandSeparatorRegex = RegExp(r'\B(?=(\d{3})+(?!\d))');

  static final _trillion = CoreDecimal.fromInt(1000000000000);
  static final _billion = CoreDecimal.fromInt(1000000000);
  static final _million = CoreDecimal.fromInt(1000000);
  static final _thousand = CoreDecimal.fromInt(1000);

  static String formatSmartDecimal(
    CoreDecimal value, {
    int maxDecimals = 6,
    int minDecimals = 0,
    int limitDecimals = 18,
    bool smartDecimal = true,
  }) {
    if (value.sign == 0) {
      return minDecimals > 0 ? '0.${'0' * minDecimals}' : '0';
    }

    final dec = value.round(scale: limitDecimals);
    final absVal = dec.abs();
    var effectivePrecision = maxDecimals;

    if (absVal < CoreDecimal.one) {
      final s = dec.toString();
      final dotIdx = s.indexOf('.');
      if (dotIdx != -1) {
        final firstSignificant = s.indexOf(_nonZeroDigitRegex, dotIdx + 1);
        if (firstSignificant != -1) {
          effectivePrecision = (firstSignificant - dotIdx - 1) + maxDecimals;
        }
      }
    } else if (smartDecimal) {
      if (absVal > CoreDecimal.thousand) {
        effectivePrecision = 2;
      } else if (absVal > CoreDecimal.hundred) {
        effectivePrecision = 4;
      }
    }

    if (effectivePrecision > limitDecimals) {
      effectivePrecision = limitDecimals;
    }

    final fixed = dec.toStringAsFixed(effectivePrecision);
    final dotIdx = fixed.indexOf('.');

    if (dotIdx == -1) {
      final intPart = fixed.length > 3 ? fixed.replaceAllMapped(_thousandSeparatorRegex, (_) => ',') : fixed;
      return minDecimals > 0 ? '$intPart.${'0' * minDecimals}' : intPart;
    }

    final rawInt = fixed.substring(0, dotIdx);
    final intPart = rawInt.length > 3 ? rawInt.replaceAllMapped(_thousandSeparatorRegex, (_) => ',') : rawInt;

    var end = fixed.length;
    final minEnd = dotIdx + 1 + minDecimals;
    while (end > minEnd && fixed.codeUnitAt(end - 1) == 48) {
      end--;
    }

    return end == dotIdx + 1 ? intPart : '$intPart.${fixed.substring(dotIdx + 1, end)}';
  }

  static String sanitizeNumber(String input) {
    return input.replaceAll(_nonNumericRegex, '');
  }

  static CoreDecimal parseDecimal(String? input, {CoreDecimal? fallback}) {
    final defaultFallback = fallback ?? CoreDecimal.zero;
    if (input == null) return defaultFallback;
    return CoreDecimal.tryParse(sanitizeNumber(input)) ?? defaultFallback;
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
