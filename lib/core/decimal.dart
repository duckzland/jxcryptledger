import 'dart:math';
import 'dart:typed_data';

final _i0 = BigInt.zero;
final _i1 = BigInt.one;
final _i2 = BigInt.two;
final _i5 = BigInt.from(5);
final _i10 = BigInt.from(10);

const _p10 = [
  1e0,
  1e1,
  1e2,
  1e3,
  1e4,
  1e5,
  1e6,
  1e7,
  1e8,
  1e9,
  1e10,
  1e11,
  1e12,
  1e13,
  1e14,
  1e15,
  1e16,
  1e17,
  1e18,
  1e19,
  1e20,
  1e21,
  1e22,
];

class CoreDecimal implements Comparable<CoreDecimal> {
  CoreDecimal._(this._value, this._scale);

  final BigInt _value;
  final int _scale;

  factory CoreDecimal.fromBigInt(BigInt value) => CoreDecimal._(value, 0);

  factory CoreDecimal.fromInt(int value) => CoreDecimal.fromBigInt(BigInt.from(value));

  static CoreDecimal fromDouble(double value) {
    if (value == 0.0) return zero;
    if (value == 1.0) return one;
    if (!value.isFinite) return parse(value.toString());

    final absVal = value.abs();
    if (absVal >= 1e-9 && absVal < 1e15) {
      for (var scale = 0; scale <= 9; scale++) {
        final scaled = value * _p10.elementAt(scale);
        final rounded = scaled.roundToDouble();
        if (rounded.abs() < 9007199254740992.0 && (rounded - scaled).abs() <= 1e-7 && rounded / _p10.elementAt(scale) == value) {
          return CoreDecimal._(BigInt.from(rounded.toInt()), scale);
        }
      }
    }

    return parse(value.toString());
  }

  factory CoreDecimal.fromJson(String value) => CoreDecimal.parse(value);

  static CoreDecimal parse(String? source, {CoreDecimal? fallback}) {
    if (source == null || source.isEmpty) {
      if (fallback != null) return fallback;
      throw FormatException('$source is not a valid format');
    }

    final len = source.length;
    var i = 0;
    var negative = false;
    var seenSign = false;

    var intVal = 0;
    var digits = 0;
    var scale = 0;
    var seenDot = false;
    var hasDigits = false;
    var useBigInt = false;

    StringBuffer? bigBuffer;

    while (i < len) {
      final c = source.codeUnitAt(i);

      if (c >= 48 && c <= 57 /* '0'..'9' */ ) {
        hasDigits = true;
        seenSign = true;
        if (seenDot) scale++;

        if (!useBigInt) {
          if (digits < 18) {
            intVal = intVal * 10 + (c - 48);
            if (intVal != 0) digits++;
          } else {
            useBigInt = true;
            bigBuffer = StringBuffer()
              ..write(negative ? '-' : '')
              ..write(intVal)
              ..writeCharCode(c);
          }
        } else {
          bigBuffer!.writeCharCode(c);
        }
        i++;
      } else if (c == 46 /* '.' */ ) {
        if (seenDot) {
          if (fallback != null) return fallback;
          throw FormatException('$source is not a valid format');
        }
        seenDot = true;
        seenSign = true;
        i++;
      } else if (c == 45 /* '-' */ || c == 43 /* '+' */ ) {
        if (seenSign || hasDigits || seenDot) {
          if (fallback != null) return fallback;
          throw FormatException('$source is not a valid format');
        }
        negative = (c == 45);
        seenSign = true;
        i++;
      } else if (c == 101 || c == 69 /* 'e' or 'E' */ ) {
        if (!hasDigits) {
          if (fallback != null) return fallback;
          throw FormatException('$source is not a valid format');
        }
        i++;
        var expNeg = false;
        var expVal = 0;
        var hasExpDigits = false;
        var seenExpSign = false;

        while (i < len) {
          final ec = source.codeUnitAt(i);
          if (ec >= 48 && ec <= 57) {
            hasExpDigits = true;
            seenExpSign = true;
            expVal = expVal * 10 + (ec - 48);
          } else if (ec == 45 || ec == 43) {
            if (seenExpSign || hasExpDigits) {
              if (fallback != null) return fallback;
              throw FormatException('$source is not a valid format');
            }
            expNeg = (ec == 45);
            seenExpSign = true;
          }
          i++;
        }
        if (!hasExpDigits) {
          if (fallback != null) return fallback;
          throw FormatException('$source is not a valid format');
        }
        scale -= expNeg ? -expVal : expVal;
        break;
      } else {
        // Skip non-numeric formatting characters ($, commas, spaces, etc.)
        i++;
      }
    }

    if (!hasDigits) {
      if (fallback != null) return fallback;
      throw FormatException('$source is not a valid format');
    }

    if (!useBigInt) {
      if (intVal == 0) return zero;
      return CoreDecimal._(BigInt.from(negative ? -intVal : intVal), scale);
    }

    return CoreDecimal._(BigInt.parse(bigBuffer.toString()), scale);
  }

  static CoreDecimal? tryParse(String? source, {CoreDecimal? fallback}) {
    if (source == null || source.isEmpty) return fallback;
    try {
      return CoreDecimal.parse(source);
    } on FormatException {
      return fallback;
    }
  }

  static BigInt _pow10(int exp) => exp < _pow10Table.length ? _pow10Table[exp] : _i10.pow(exp);

  static final List<BigInt> _pow10Table = List.generate(64, (i) => BigInt.from(10).pow(i), growable: false);
  static final pattern = RegExp(r'^([+-]?\d*)(?:\.(\d*))?(?:[eE]([+-]?\d+))?$');
  static final zero = CoreDecimal.fromInt(0);
  static final one = CoreDecimal.fromInt(1);
  static final ten = CoreDecimal.fromInt(10);
  static final hundred = CoreDecimal.fromInt(100);
  static final thousand = CoreDecimal.fromInt(1000);

  late final String _string = _buildString();
  late final CoreDecimal rescaled = () {
    if (_value == _i0) return zero;
    if (_value.isOdd) return this;

    var v = _value;
    var s = _scale;

    final p8 = _pow10(8);
    while (v.remainder(p8) == _i0) {
      v ~/= p8;
      s -= 8;
    }

    while (!v.isOdd && v.remainder(_i10) == _i0) {
      v ~/= _i10;
      s--;
    }

    return s == _scale ? this : CoreDecimal._(v, s);
  }();

  bool get isInteger => _scale <= 0 || rescaled._scale <= 0;

  int get precision {
    final absVal = _value.isNegative ? -_value : _value;
    final intPart = _scale > 0 ? absVal ~/ _pow10(_scale) : (_scale < 0 ? absVal * _pow10(-_scale) : absVal);
    return scale + intPart.toString().length;
  }

  int get sign => _value.sign;
  int get scale => _scale <= 0 ? 0 : max(rescaled._scale, 0);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! CoreDecimal) return false;
    if (_scale == other._scale) return _value == other._value;
    return compareTo(other) == 0;
  }

  @override
  int get hashCode => Object.hash(rescaled._value, rescaled._scale);

  @override
  String toString() => _string;

  String _buildString() {
    if (_value == _i0) return '0';

    final isNeg = _value.isNegative;
    final absVal = isNeg ? -_value : _value;

    // Fast path: int.toString() is ~3x faster than BigInt.toString() on 64-bit VMs
    final raw = absVal.isValidInt ? absVal.toInt().toString() : absVal.toString();

    var s = _scale;
    var end = raw.length;
    while (s > 0 && end > 1 && raw.codeUnitAt(end - 1) == 48) {
      end--;
      s--;
    }

    // Fast path for pure integers (no decimal point or trailing zero padding needed)
    if (s == 0) {
      if (!isNeg && end == raw.length) return raw;
      final v = end == raw.length ? raw : raw.substring(0, end);
      return isNeg ? '-$v' : v;
    }

    final signLen = isNeg ? 1 : 0;

    // Positive exponent (e.g., 1200 with s = -2 -> "1200")
    if (s < 0) {
      final totalLen = signLen + end - s;
      final buf = Uint8List(totalLen)..fillRange(signLen + end, totalLen, 48);
      if (isNeg) buf[0] = 45; // '-'
      for (var i = 0; i < end; i++) {
        buf[signLen + i] = raw.codeUnitAt(i);
      }
      return String.fromCharCodes(buf);
    }

    // Small fraction < 1 (e.g., 0.000123)
    if (end <= s) {
      final leadingZeros = s - end;
      final totalLen = signLen + 2 + leadingZeros + end; // sign + "0." + zeros + digits
      final buf = Uint8List(totalLen)..fillRange(signLen + 2, signLen + 2 + leadingZeros, 48);
      var pos = 0;
      if (isNeg) buf[pos++] = 45; // '-'
      buf[pos++] = 48; // '0'
      buf[pos++] = 46; // '.'
      pos += leadingZeros;
      for (var i = 0; i < end; i++) {
        buf[pos + i] = raw.codeUnitAt(i);
      }
      return String.fromCharCodes(buf);
    }

    // Standard mixed decimal (e.g., 123.45)
    final split = end - s;
    final totalLen = signLen + end + 1; // sign + digits + '.'
    final buf = Uint8List(totalLen);
    var pos = 0;
    if (isNeg) buf[pos++] = 45; // '-'
    for (var i = 0; i < split; i++) {
      buf[pos++] = raw.codeUnitAt(i);
    }
    buf[pos++] = 46; // '.'
    for (var i = split; i < end; i++) {
      buf[pos++] = raw.codeUnitAt(i);
    }
    return String.fromCharCodes(buf);
  }

  String toJson() => toString();

  @override
  int compareTo(CoreDecimal other) {
    if (identical(this, other)) return 0;

    final s1 = _value.sign;
    final s2 = other._value.sign;
    if (s1 != s2) return s1.compareTo(s2);
    if (s1 == 0) return 0;
    if (_scale == other._scale) return _value.compareTo(other._value);

    if (_scale < other._scale) {
      return (_value * _pow10(other._scale - _scale)).compareTo(other._value);
    } else {
      return _value.compareTo(other._value * _pow10(_scale - other._scale));
    }
  }

  CoreDecimal operator +(CoreDecimal other) {
    if (_value == _i0) return other;
    if (other._value == _i0) return this;
    if (_scale == other._scale) {
      return CoreDecimal._(_value + other._value, _scale);
    }
    if (_scale < other._scale) {
      return CoreDecimal._(_value * _pow10(other._scale - _scale) + other._value, other._scale);
    }
    return CoreDecimal._(_value + other._value * _pow10(_scale - other._scale), _scale);
  }

  CoreDecimal operator -(CoreDecimal other) {
    if (other._value == _i0) return this;
    if (_value == _i0) return -other;
    if (_scale == other._scale) {
      return CoreDecimal._(_value - other._value, _scale);
    }
    if (_scale < other._scale) {
      return CoreDecimal._(_value * _pow10(other._scale - _scale) - other._value, other._scale);
    }
    return CoreDecimal._(_value - other._value * _pow10(_scale - other._scale), _scale);
  }

  CoreDecimal operator *(CoreDecimal other) {
    if (identical(this, zero) || identical(other, zero)) return zero;
    if (identical(this, one)) return other;
    if (identical(other, one)) return this;
    return CoreDecimal._(_value * other._value, _scale + other._scale);
  }

  CoreDecimal operator %(CoreDecimal other) {
    if (other._value == _i0) throw UnsupportedError('Division by zero');
    if (_value == _i0) return zero;
    if (_scale == other._scale) {
      return CoreDecimal._(_value % other._value, _scale);
    }
    if (_scale < other._scale) {
      return CoreDecimal._((_value * _pow10(other._scale - _scale)) % other._value, other._scale);
    }
    return CoreDecimal._(_value % (other._value * _pow10(_scale - other._scale)), _scale);
  }

  CoreDecimal operator /(CoreDecimal other) => divide(other, scale: 18);

  BigInt operator ~/(CoreDecimal other) {
    if (other._value == _i0) throw UnsupportedError('Division by zero');
    if (_value == _i0) return _i0;
    if (_scale == other._scale) return _value ~/ other._value;
    if (_scale < other._scale) {
      return (_value * _pow10(other._scale - _scale)) ~/ other._value;
    }
    return _value ~/ (other._value * _pow10(_scale - other._scale));
  }

  CoreDecimal operator -() => _value == _i0 ? zero : CoreDecimal._(-_value, _scale);

  bool operator <(CoreDecimal other) => compareTo(other) < 0;

  bool operator <=(CoreDecimal other) => compareTo(other) <= 0;

  bool operator >(CoreDecimal other) => compareTo(other) > 0;

  bool operator >=(CoreDecimal other) => compareTo(other) >= 0;

  CoreDecimal divide(CoreDecimal other, {int scale = 18}) {
    if (other._value == _i0) throw UnsupportedError('Division by zero');
    if (_value == _i0) return zero;

    var num = _value;
    var den = other._value;
    final scaleDiff = _scale - other._scale;

    final netScale = scale - scaleDiff;
    if (netScale >= 0) {
      final scaledNum = netScale == 0 ? num : num * _pow10(netScale);
      final quotient = scaledNum ~/ den;

      if (scaledNum.remainder(den) != _i0 && scale < 18) {
        return divideExactFiniteOrTruncate(num, den, scaleDiff, scale);
      }
      return CoreDecimal._(quotient, scale).rescaled;
    }

    return divideExactFiniteOrTruncate(num, den, scaleDiff, scale);
  }

  CoreDecimal divideExactFiniteOrTruncate(BigInt num, BigInt den, int scaleDiff, int scale) {
    if (scaleDiff < 0) {
      num *= _pow10(-scaleDiff);
    } else if (scaleDiff > 0) {
      den *= _pow10(scaleDiff);
    }

    if (den.isNegative) {
      num = -num;
      den = -den;
    }

    var tempDen = den;
    var twos = 0;
    while (tempDen.isEven) {
      tempDen ~/= _i2;
      twos++;
    }
    var fives = 0;
    while (tempDen % _i5 == _i0) {
      tempDen ~/= _i5;
      fives++;
    }

    if (num % tempDen == _i0) {
      final reducedNum = num ~/ tempDen;
      final targetScale = twos > fives ? twos : fives;
      final scaled = twos < targetScale
          ? reducedNum * _i2.pow(targetScale - twos)
          : (fives < targetScale ? reducedNum * _i5.pow(targetScale - fives) : reducedNum);
      return CoreDecimal._(scaled, targetScale).rescaled;
    }

    final quotient = (num * _pow10(scale)) ~/ den;
    return CoreDecimal._(quotient, scale).rescaled;
  }

  CoreDecimal inverse({int scale = 18}) => one.divide(this, scale: scale);

  CoreDecimal pow(int exponent, {int scaleOnNegative = 36}) {
    if (exponent == 0) return one;
    if (exponent == 1) return this;
    if (exponent > 0) {
      return CoreDecimal._(_value.pow(exponent), _scale * exponent).rescaled;
    }
    final posExp = -exponent;
    return one.divide(CoreDecimal._(_value.pow(posExp), _scale * posExp), scale: scaleOnNegative);
  }

  CoreDecimal remainder(CoreDecimal other) {
    if (other._value == _i0) throw UnsupportedError('Division by zero');
    if (_value == _i0) return zero;
    if (_scale == other._scale) {
      return CoreDecimal._(_value.remainder(other._value), _scale);
    }
    if (_scale < other._scale) {
      return CoreDecimal._((_value * _pow10(other._scale - _scale)).remainder(other._value), other._scale);
    }
    return CoreDecimal._(_value.remainder(other._value * _pow10(_scale - other._scale)), _scale);
  }

  String toStringAsPrecision(int precision) {
    assert(precision > 0);

    if (_value == _i0) {
      return precision == 1 ? '0' : '0.${'0' * (precision - 1)}';
    }

    final isNeg = _value.isNegative;
    final absValue = isNeg ? -_value : _value;
    final digits = absValue.toString().length;
    final shiftExp = precision - digits;
    var finalScale = _scale + shiftExp;

    BigInt roundedUnscaled;
    if (shiftExp >= 0) {
      roundedUnscaled = shiftExp == 0 ? absValue : absValue * _pow10(shiftExp);
    } else {
      final divisor = _pow10(-shiftExp);
      final quotient = absValue ~/ divisor;
      final remainder = absValue.remainder(divisor);
      roundedUnscaled = (remainder << 1) >= divisor ? quotient + _i1 : quotient;
    }

    if (roundedUnscaled >= _pow10(precision)) {
      roundedUnscaled ~/= _i10;
      finalScale--;
    }

    final raw = roundedUnscaled.toString();
    final prefix = isNeg ? '-' : '';

    if (finalScale <= 0) {
      return finalScale == 0 ? '$prefix$raw' : '$prefix$raw${'0' * -finalScale}';
    }
    if (raw.length <= finalScale) {
      return '${prefix}0.${'0' * (finalScale - raw.length)}$raw';
    }
    final split = raw.length - finalScale;
    return '$prefix${raw.substring(0, split)}.${raw.substring(split)}';
  }

  CoreDecimal abs() => _value.isNegative ? CoreDecimal._(-_value, _scale) : this;

  CoreDecimal floor({int scale = 0}) => _roundToScale(scale, _Rounding.floor);

  CoreDecimal ceil({int scale = 0}) => _roundToScale(scale, _Rounding.ceil);

  CoreDecimal round({int scale = 0}) => _roundToScale(scale, _Rounding.halfUp);

  CoreDecimal _roundToScale(int scale, _Rounding mode) {
    if (scale >= _scale) return this;
    final divisor = _pow10(_scale - scale);
    var q = _value ~/ divisor;
    final r = _value.remainder(divisor);
    if (r != _i0) {
      final negative = _value.isNegative;
      if (mode == _Rounding.floor) {
        if (negative) q -= _i1;
      } else if (mode == _Rounding.ceil) {
        if (!negative) q += _i1;
      } else if (mode == _Rounding.halfUp) {
        if (((negative ? -r : r) << 1) >= divisor) q += negative ? -_i1 : _i1;
      }
    }
    return CoreDecimal._(q, scale);
  }

  CoreDecimal truncate({int scale = 0}) => _roundToScale(scale, _Rounding.truncate);

  CoreDecimal shift(int value) => value == 0 ? this : CoreDecimal._(_value, _scale - value);

  CoreDecimal clamp(CoreDecimal lowerLimit, CoreDecimal upperLimit) =>
      this < lowerLimit ? lowerLimit : (this > upperLimit ? upperLimit : this);

  BigInt toBigInt() {
    if (_scale == 0) return _value;
    if (_scale > 0) return _value ~/ _pow10(_scale);
    return _value * _pow10(-_scale);
  }

  double toDouble() {
    if (_value.bitLength <= 53) {
      if (_scale >= 0 && _scale <= 22) return _value.toDouble() / _p10[_scale];
      if (_scale < 0 && _scale >= -22) return _value.toDouble() * _p10[-_scale];
    }
    final digits = _value.isValidInt ? _value.toInt().toString() : '$_value';
    return double.parse('${digits}e${-_scale}');
  }

  String toStringAsFixed(int fractionDigits) {
    assert(fractionDigits >= 0);
    if (fractionDigits == 0) return round().toBigInt().toString();

    final rounded = round(scale: fractionDigits);
    final isNeg = rounded._value.isNegative;
    final absVal = isNeg ? -rounded._value : rounded._value;
    final shift = fractionDigits - rounded._scale;
    final scaled = shift == 0 ? absVal : (shift > 0 ? absVal * _pow10(shift) : absVal ~/ _pow10(-shift));

    final raw = scaled.toString();
    final prefix = isNeg ? '-' : '';
    if (raw.length <= fractionDigits) {
      return '${prefix}0.${'0' * (fractionDigits - raw.length)}$raw';
    }
    final split = raw.length - fractionDigits;
    return '$prefix${raw.substring(0, split)}.${raw.substring(split)}';
  }

  String toStringAsExponential([int fractionDigits = 0]) {
    assert(fractionDigits >= 0);

    if (_value == _i0) {
      return fractionDigits > 0 ? '0.${'0' * fractionDigits}e+0' : '0e+0';
    }

    final isNeg = _value.isNegative;
    final absValue = isNeg ? -_value : _value;
    final digits = absValue.toString().length;
    var eValue = digits - _scale - 1;

    final targetDigits = fractionDigits + 1;
    final shiftExp = targetDigits - digits;
    BigInt roundedUnscaled;
    if (shiftExp >= 0) {
      roundedUnscaled = shiftExp == 0 ? absValue : absValue * _pow10(shiftExp);
    } else {
      final divisor = _pow10(-shiftExp);
      final quotient = absValue ~/ divisor;
      final remainder = absValue.remainder(divisor);
      roundedUnscaled = (remainder << 1) >= divisor ? quotient + _i1 : quotient;
    }

    if (roundedUnscaled >= _pow10(targetDigits)) {
      roundedUnscaled ~/= _i10;
      eValue++;
    }

    final raw = roundedUnscaled.toString();
    final prefix = isNeg ? '-' : '';
    final expSign = eValue >= 0 ? '+' : '';
    if (fractionDigits == 0) {
      return '$prefix${raw}e$expSign$eValue';
    }
    return '$prefix${raw[0]}.${raw.substring(1)}e$expSign$eValue';
  }

  String toStringAdaptiveRounding({int maxDecimals = 18}) => toDecimalAdaptiveRounding(maxDecimals: maxDecimals).toString();

  String toStringFormatted({int maxDecimals = 6, int minDecimals = 0, int limitDecimals = 18, bool smartDecimal = true}) {
    if (_value == _i0) {
      return minDecimals > 0 ? '0.${'0' * minDecimals}' : '0';
    }

    final dec = _scale > limitDecimals ? round(scale: limitDecimals) : this;
    if (dec._value == _i0) {
      return minDecimals > 0 ? '0.${'0' * minDecimals}' : '0';
    }

    final isNeg = dec._value.isNegative;
    final absVal = isNeg ? -dec._value : dec._value;
    var effectivePrecision = maxDecimals;

    var digits = ((absVal.bitLength * 1233) >> 12) + 1;
    if (absVal < _pow10(digits - 1)) digits--;

    if (dec._scale > digits) {
      effectivePrecision = (dec._scale - digits) + maxDecimals;
    } else if (smartDecimal) {
      final intDigits = digits - dec._scale;
      if (intDigits > 4 || (intDigits == 4 && absVal > _pow10(dec._scale + 3))) {
        effectivePrecision = 2;
      } else if (intDigits > 3 || (intDigits == 3 && absVal > _pow10(dec._scale + 2))) {
        effectivePrecision = 4;
      }
    }

    if (effectivePrecision > limitDecimals) {
      effectivePrecision = limitDecimals;
    }

    final rounded = dec._scale > effectivePrecision ? dec.round(scale: effectivePrecision) : dec;
    final rAbs = rounded._value.isNegative ? -rounded._value : rounded._value;

    final shift = effectivePrecision - rounded._scale;
    final scaled = shift == 0 ? rAbs : (shift > 0 ? rAbs * _pow10(shift) : rAbs ~/ _pow10(-shift));

    final raw = scaled.isValidInt ? scaled.toInt().toString() : scaled.toString();

    String rawInt;
    String rawFrac;
    if (effectivePrecision == 0) {
      rawInt = raw;
      rawFrac = '';
    } else if (raw.length <= effectivePrecision) {
      rawInt = '0';
      rawFrac = '${'0' * (effectivePrecision - raw.length)}$raw';
    } else {
      final split = raw.length - effectivePrecision;
      rawInt = raw.substring(0, split);
      rawFrac = raw.substring(split);
    }

    var fracEnd = rawFrac.length;
    while (fracEnd > minDecimals && rawFrac.codeUnitAt(fracEnd - 1) == 48) {
      fracEnd--;
    }
    final padFracZeros = minDecimals > fracEnd ? minDecimals - fracEnd : 0;
    final finalFracLen = fracEnd + padFracZeros;

    final intLen = rawInt.length;
    final commas = (intLen - 1) ~/ 3;
    final signLen = isNeg ? 1 : 0;
    final dotLen = finalFracLen > 0 ? 1 : 0;
    final totalLen = signLen + intLen + commas + dotLen + finalFracLen;

    final buf = Uint8List(totalLen);
    var pos = 0;
    if (isNeg) buf[pos++] = 45; // '-'

    var firstGroup = intLen % 3;
    if (firstGroup == 0) firstGroup = 3;
    for (var i = 0; i < intLen; i++) {
      if (i > 0 && (i - firstGroup) % 3 == 0) {
        buf[pos++] = 44; // ','
      }
      buf[pos++] = rawInt.codeUnitAt(i);
    }

    if (finalFracLen > 0) {
      buf[pos++] = 46; // '.'
      for (var i = 0; i < fracEnd; i++) {
        buf[pos++] = rawFrac.codeUnitAt(i);
      }
      for (var i = 0; i < padFracZeros; i++) {
        buf[pos++] = 48; // '0'
      }
    }

    return String.fromCharCodes(buf);
  }

  CoreDecimal toDecimal({int? scaleOnInfinitePrecision, BigInt Function(CoreDecimal)? toBigInt}) {
    if (scaleOnInfinitePrecision == null) return this;
    if (_scale <= scaleOnInfinitePrecision) return this;

    if (toBigInt != null) {
      final factor = CoreDecimal._(_pow10(scaleOnInfinitePrecision), 0);
      final scaled = toBigInt(this * factor);
      return CoreDecimal._(scaled, scaleOnInfinitePrecision).rescaled;
    }

    return round(scale: scaleOnInfinitePrecision).rescaled;
  }

  CoreDecimal toDecimalAdaptiveRounding({int maxDecimals = 18}) {
    if (_value == _i0) return zero;
    if (_scale <= 18 && maxDecimals >= 18) return this;

    final capped = _scale > 18 ? round(scale: 18) : this;
    if (maxDecimals >= 18) return capped;
    if (capped._value == _i0) return zero;

    var effectivePrecision = maxDecimals;

    if (capped._scale > 0) {
      final absVal = capped._value.isNegative ? -capped._value : capped._value;
      var digits = ((absVal.bitLength * 1233) >> 12) + 1;
      if (absVal < _pow10(digits - 1)) digits--;

      if (capped._scale > digits) {
        effectivePrecision = (capped._scale - digits) + maxDecimals;
      }
    }

    if (effectivePrecision >= 18) return capped;

    return capped.round(scale: effectivePrecision);
  }
}

extension BigIntExt on BigInt {
  CoreDecimal toDecimal() => CoreDecimal.fromBigInt(this);
}

extension IntExt on int {
  CoreDecimal toDecimal() => CoreDecimal.fromInt(this);
}

enum _Rounding { truncate, floor, ceil, halfUp }
