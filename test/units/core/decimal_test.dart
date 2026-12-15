import 'dart:convert';

import 'package:jxledger/core/decimal.dart';
import 'package:test/test.dart';

import '../../support/performance.dart';
import '../../support/units.dart';

void main() {
  final List<PerformanceResult> report = [];
  CoreDecimal dec(String value) => CoreDecimal.parse(value);

  tearDownAll(() {
    if (report.isNotEmpty) {
      reportPerformance('CoreDecimal Test', report);
    }
  });

  group('CoreDecimal factories, constants, and extensions', () {
    test('fromBigInt, fromInt, fromJson, parse, tryParse', () {
      expect(CoreDecimal.fromBigInt(BigInt.from(1234567890123456789)), d('1234567890123456789'));
      expect(CoreDecimal.fromBigInt(BigInt.zero), CoreDecimal.zero);
      expect(CoreDecimal.fromInt(0), CoreDecimal.zero);
      expect(CoreDecimal.fromInt(1), CoreDecimal.one);
      expect(CoreDecimal.fromInt(10), CoreDecimal.ten);
      expect(CoreDecimal.fromInt(-42), d('-42'));
      expect(CoreDecimal.fromJson('987.654'), d('987.654'));

      // Scientific notation, signs, leading/trailing decimals
      expect(CoreDecimal.parse('+12.30'), d('12.3'));
      expect(CoreDecimal.parse('-0.000'), CoreDecimal.zero);
      expect(CoreDecimal.parse('.5'), d('0.5'));
      expect(CoreDecimal.parse('-.5'), d('-0.5'));
      expect(CoreDecimal.parse('5.'), d('5'));
      expect(CoreDecimal.parse('1.23e4'), d('12300'));
      expect(CoreDecimal.parse('1.23E+4'), d('12300'));
      expect(CoreDecimal.parse('1.23e-4'), d('0.000123'));
      expect(CoreDecimal.parse('-2.5E-2'), d('-0.025'));

      // Formatted / sanitized inputs (currency, commas, whitespace, >18 digits)
      expect(CoreDecimal.parse(r'$12,333.004'), d('12333.004'));
      expect(CoreDecimal.parse(r'-$1,250,000.99'), d('-1250000.99'));
      expect(CoreDecimal.parse('  1 234 567.89 USD '), d('1234567.89'));
      expect(CoreDecimal.parse(r'$123,456,789,012,345,678,901.23'), d('123456789012345678901.23'));

      // Strict error throwing on malformed inputs
      expect(() => CoreDecimal.parse('invalid'), throwsFormatException);
      expect(() => CoreDecimal.parse(''), throwsFormatException);
      expect(() => CoreDecimal.parse(null), throwsFormatException);
      expect(() => CoreDecimal.parse(r'$---'), throwsFormatException);
      expect(() => CoreDecimal.parse('12.34.56'), throwsFormatException);
      expect(() => CoreDecimal.parse('12-34'), throwsFormatException);
      expect(() => CoreDecimal.parse('100 EUR'), throwsFormatException); // Stray 'E' without exponent

      // tryParse with sanitization, signs, null & custom fallback
      expect(CoreDecimal.tryParse('123.45'), d('123.45'));
      expect(CoreDecimal.tryParse(r'$12,333.004'), d('12333.004'));
      expect(CoreDecimal.tryParse(' BTC 1,234.50 USD '), d('1234.50'));
      expect(CoreDecimal.tryParse(r' -$1,234.50 '), d('-1234.50'));
      expect(CoreDecimal.tryParse(' +1,234.50 '), d('1234.50'));
      expect(CoreDecimal.tryParse('-'), isNull);
      expect(CoreDecimal.tryParse('12-34'), isNull);
      expect(CoreDecimal.tryParse('abc'), isNull);
      expect(CoreDecimal.tryParse('12.34.56'), isNull);
      expect(CoreDecimal.tryParse(null), isNull);
      expect(CoreDecimal.tryParse('bad', fallback: d('7')), d('7'));
      expect(CoreDecimal.tryParse('abc', fallback: CoreDecimal.zero), CoreDecimal.zero);
      expect(CoreDecimal.tryParse('', fallback: CoreDecimal.zero), CoreDecimal.zero);
      expect(CoreDecimal.tryParse('', fallback: CoreDecimal.one), CoreDecimal.one);
      expect(CoreDecimal.tryParse(null, fallback: d('-1')), d('-1'));

      report.add(measure('parse (CoreDecimal)', () => CoreDecimal.parse('123456.789012')));
      report.add(measure('parse formatted (CoreDecimal)', () => CoreDecimal.parse(r'$12,333.004')));
    });

    test('BigIntExt and IntExt toDecimal()', () {
      expect(0.toDecimal(), CoreDecimal.zero);
      expect((-99).toDecimal(), d('-99'));
      expect(BigInt.from(1000).toDecimal(), d('1000'));
      expect(BigInt.from(-55).toDecimal(), d('-55'));
    });

    test('fromDouble fast paths and exact fallbacks', () {
      // Zero and identity singletons
      expect(CoreDecimal.fromDouble(0.0), CoreDecimal.zero);
      expect(CoreDecimal.fromDouble(-0.0), CoreDecimal.zero);
      expect(CoreDecimal.fromDouble(1.0), CoreDecimal.one);

      // Standard financial decimals (hit fast scaling loop)
      expect(CoreDecimal.fromDouble(0.1), CoreDecimal.parse('0.1'));
      expect(CoreDecimal.fromDouble(-0.25), CoreDecimal.parse('-0.25'));
      expect(CoreDecimal.fromDouble(19.99), CoreDecimal.parse('19.99'));
      expect(CoreDecimal.fromDouble(100.0), CoreDecimal.parse('100'));
      expect(CoreDecimal.fromDouble(0.000000125), CoreDecimal.parse('0.000000125'));

      // >53-bit significand aliasing boundary (falls back to parse(toString()))
      expect(CoreDecimal.fromDouble(123456789.12345679), CoreDecimal.parse('123456789.12345679'));

      // Extreme exponents outside [1e-9, 1e15) (fall back to parse(toString()))
      expect(CoreDecimal.fromDouble(1e-12), CoreDecimal.parse('1e-12'));
      expect(CoreDecimal.fromDouble(1e18), CoreDecimal.parse('1e18'));

      // Non-finite values throw FormatException
      expect(() => CoreDecimal.fromDouble(double.nan), throwsFormatException);
      expect(() => CoreDecimal.fromDouble(double.infinity), throwsFormatException);
      expect(() => CoreDecimal.fromDouble(double.negativeInfinity), throwsFormatException);

      report.add(measure('fromDouble (fast)', () => CoreDecimal.fromDouble(1.23456789)));
      report.add(measure('fromDouble (fallback)', () => CoreDecimal.fromDouble(123456789.12345679)));
    });

    test('divideExactFiniteOrTruncate direct coverage', () {
      // 1. scaleDiff < 0 (num *= _pow10(-scaleDiff))
      expect(d('1').divideExactFiniteOrTruncate(BigInt.from(1), BigInt.from(4), -2, 1), d('25'));

      // 2. scaleDiff > 0 (den *= _pow10(scaleDiff))
      expect(d('1').divideExactFiniteOrTruncate(BigInt.from(1), BigInt.from(4), 2, 1), d('0.0025'));

      // 3. Negative denominator normalization (den.isNegative)
      expect(d('1').divideExactFiniteOrTruncate(BigInt.from(1), BigInt.from(-8), 0, 1), d('-0.125'));
      expect(d('1').divideExactFiniteOrTruncate(BigInt.from(-1), BigInt.from(-8), 0, 1), d('0.125'));

      // 4. Reducible non-2/5 factor in denominator (num % tempDen == 0, e.g. 6 / 48 -> 1 / 8)
      expect(d('1').divideExactFiniteOrTruncate(BigInt.from(6), BigInt.from(48), 0, 1), d('0.125'));

      // 5. twos < targetScale vs fives < targetScale alignment
      expect(d('1').divideExactFiniteOrTruncate(BigInt.from(1), BigInt.from(25), 0, 1), d('0.04'));
      expect(d('1').divideExactFiniteOrTruncate(BigInt.from(1), BigInt.from(16), 0, 1), d('0.0625'));

      // 6. Non-terminating fallback truncation ((num * _pow10(scale)) ~/ den)
      expect(d('1').divideExactFiniteOrTruncate(BigInt.from(2), BigInt.from(3), 0, 4), d('0.6666'));
      expect(d('1').divideExactFiniteOrTruncate(BigInt.from(-2), BigInt.from(3), 0, 4), d('-0.6666'));
    });
  });

  group('CoreDecimal getters, equality, and comparisons', () {
    test('isInteger, sign, scale, precision', () {
      expect(CoreDecimal.zero.isInteger, isTrue);
      expect(d('42').isInteger, isTrue);
      expect(d('42.000').isInteger, isTrue);
      expect(d('-42.0').isInteger, isTrue);
      expect(d('42.001').isInteger, isFalse);

      expect(d('-0.001').sign, -1);
      expect(CoreDecimal.zero.sign, 0);
      expect(d('0.000').sign, 0);
      expect(d('0.001').sign, 1);

      expect(CoreDecimal.zero.scale, 0);
      expect(d('100').scale, 0);
      expect(d('100.00').scale, 0);
      expect(d('123.4500').scale, 2);
      expect(d('0.0007').scale, 4);

      expect(CoreDecimal.zero.precision, 1);
      expect(d('100').precision, 3);
      expect(d('123.4500').precision, 5);
      expect(d('0.007').precision, 4);
    });

    test('==, hashCode, compareTo, <, <=, >, >=', () {
      expect(d('10.50') == d('10.5'), isTrue);
      expect(d('10.50').hashCode, d('10.5').hashCode);
      expect(d('-0.0') == CoreDecimal.zero, isTrue);
      expect(d('-0.0').hashCode, CoreDecimal.zero.hashCode);
      expect(d('10.5') == Object(), isFalse);

      expect(d('1.5').compareTo(d('1.50')), 0);
      expect(d('1.49').compareTo(d('1.5')), lessThan(0));
      expect(d('1.51').compareTo(d('1.5')), greaterThan(0));

      expect(d('2') < d('3'), isTrue);
      expect(d('3') < d('3'), isFalse);
      expect(d('3') <= d('3'), isTrue);
      expect(d('2') <= d('3'), isTrue);
      expect(d('4') > d('3'), isTrue);
      expect(d('3') > d('3'), isFalse);
      expect(d('3') >= d('3'), isTrue);
      expect(d('4') >= d('3'), isTrue);
    });
  });

  group('CoreDecimal arithmetic operators & methods', () {
    test('+, -, unary -, *, %, ~/, remainder', () {
      expect(d('0.1') + d('0.2'), d('0.3'));
      expect(d('-5.5') + d('2.25'), d('-3.25'));

      expect(d('1.00') - d('0.99'), d('0.01'));
      expect(d('2.5') - d('5.0'), d('-2.5'));

      expect(-d('12.34'), d('-12.34'));
      expect(-d('-12.34'), d('12.34'));
      expect(-CoreDecimal.zero, CoreDecimal.zero);

      expect(d('1.25') * d('0.4'), d('0.5'));
      expect(d('-1.5') * d('-2.0'), d('3'));
      expect(d('99.99') * CoreDecimal.zero, CoreDecimal.zero);

      expect(d('10') ~/ d('3'), BigInt.from(3));
      expect(d('-10') ~/ d('3'), BigInt.from(-3));
      expect(d('10.5') ~/ d('2.5'), BigInt.from(4));

      // Modulo (%) vs remainder
      expect(d('10.5') % d('3'), d('1.5'));
      expect(d('-10.5') % d('3'), d('1.5'));
      expect(d('10.5').remainder(d('3')), d('1.5'));
      expect(d('-10.5').remainder(d('3')), d('-1.5'));
      expect(d('10.5').remainder(d('-3')), d('1.5'));

      report.add(measure('add (CoreDecimal)', () => d('12345.6789') + d('98765.4321')));
      report.add(measure('multiply (CoreDecimal)', () => d('123.456') * d('78.9')));
    });

    test('/, divide, inverse, and pow', () {
      // Exact terminating base-10 divisions
      expect(d('1.23456789') / d('0.1'), d('12.3456789'));
      expect(d('1') / d('8'), d('0.125'));
      expect(d('3') / d('20'), d('0.15'));
      expect(d('1').divide(d('16'), scale: 2), d('0.0625'));
      expect(d('-1') / d('4'), d('-0.25'));
      expect(d('1') / d('-4'), d('-0.25'));

      // Repeating divisions (half-up rounding at scale)
      expect(d('1').divide(d('3'), scale: 4), d('0.3333'));
      expect(d('2').divide(d('3'), scale: 4), d('0.6666'));
      expect(d('-2').divide(d('3'), scale: 4), d('-0.6666'));
      expect(CoreDecimal.zero / d('7'), CoreDecimal.zero);
      expect(() => d('1') / CoreDecimal.zero, throwsUnsupportedError);
      expect(() => d('1').divide(CoreDecimal.zero), throwsUnsupportedError);

      // inverse
      expect(d('4').inverse(), d('0.25'));
      expect(d('-5').inverse(), d('-0.2'));
      expect(d('3').inverse(scale: 4), d('0.3333'));
      expect(d('6').inverse(scale: 4), d('0.1666'));
      expect(() => CoreDecimal.zero.inverse(), throwsUnsupportedError);

      // pow
      expect(d('5').pow(0), CoreDecimal.one);
      expect(CoreDecimal.zero.pow(0), CoreDecimal.one);
      expect(d('1.5').pow(3), d('3.375'));
      expect(d('-2').pow(3), d('-8'));
      expect(d('2').pow(-3), d('0.125'));
      expect(d('3').pow(-2, scaleOnNegative: 4), d('0.1111'));

      report.add(measure('pow (positive)', () => d('1.05').pow(12)));
      report.add(measure('pow (negative)', () => d('1.05').pow(-12)));
    });

    test('abs, shift, clamp', () {
      expect(d('-12.34').abs(), d('12.34'));
      expect(d('12.34').abs(), d('12.34'));
      expect(CoreDecimal.zero.abs(), CoreDecimal.zero);

      expect(d('12.34').shift(0), d('12.34'));
      expect(d('12.34').shift(2), d('1234'));
      expect(d('12.34').shift(4), d('123400'));
      expect(d('12.34').shift(-2), d('0.1234'));
      expect(d('12.34').shift(-4), d('0.001234'));

      expect(d('15').clamp(d('0'), d('10')), d('10'));
      expect(d('-5').clamp(d('0'), d('10')), d('0'));
      expect(d('5').clamp(d('0'), d('10')), d('5'));
      expect(d('0').clamp(d('0'), d('10')), d('0'));
      expect(d('10').clamp(d('0'), d('10')), d('10'));
    });
  });

  group('CoreDecimal rounding & conversions', () {
    test('floor, ceil, round, truncate', () {
      // Default scale = 0
      expect(d('2.9').floor(), d('2'));
      expect(d('-2.1').floor(), d('-3'));
      expect(d('2.1').ceil(), d('3'));
      expect(d('-2.9').ceil(), d('-2'));
      expect(d('2.5').round(), d('3'));
      expect(d('-2.5').round(), d('-3'));
      expect(d('2.9').truncate(), d('2'));
      expect(d('-2.9').truncate(), d('-2'));

      // Custom scale
      expect(d('2.39').floor(scale: 1), d('2.3'));
      expect(d('-2.31').floor(scale: 1), d('-2.4'));
      expect(d('2.31').ceil(scale: 1), d('2.4'));
      expect(d('-2.39').ceil(scale: 1), d('-2.3'));
      expect(d('2.35').round(scale: 1), d('2.4'));
      expect(d('-2.35').round(scale: 1), d('-2.4'));
      expect(d('2.39').truncate(scale: 1), d('2.3'));
      expect(d('-2.39').truncate(scale: 1), d('-2.3'));

      // Scale larger than current scale returns unchanged
      expect(d('2.3').round(scale: 5), d('2.3'));
    });

    test('toBigInt, toDouble, and toDecimal', () {
      expect(d('12.99').toBigInt(), BigInt.from(12));
      expect(d('-12.99').toBigInt(), BigInt.from(-12));
      expect(d('1.2e3').toBigInt(), BigInt.from(1200));
      expect(CoreDecimal.zero.toBigInt(), BigInt.zero);

      expect(d('12.3456789').toDouble(), 12.3456789);
      expect(d('-0.000125').toDouble(), -0.000125);
      expect(d('1e25').toDouble(), 1e25); // tests > 22 scale fallback path
      expect(d('1e-25').toDouble(), 1e-25); // tests < -22 scale fallback path

      final exact = d('12.34');
      expect(exact.toDecimal(), exact);
      expect(exact.toDecimal(scaleOnInfinitePrecision: 1), d('12.3')); // _scale <= scaleOnInfinitePrecision

      final third = d('1') / d('3');
      expect(third.toDecimal(scaleOnInfinitePrecision: 4), d('0.3333'));
      expect(third.toDecimal(scaleOnInfinitePrecision: 4, toBigInt: (val) => val.ceil().toBigInt()), d('0.3334'));

      report.add(measure('toDouble (CoreDecimal)', () => d('12345.6789').toDouble()));
    });

    test('toDecimalAdaptiveRounding handles precision, bounds, and signs', () {
      expect(d('0.123456789012345678901234').toDecimalAdaptiveRounding(), d('0.123456789012345679'));
      expect(d('0.000123456789').toDecimalAdaptiveRounding(maxDecimals: 6), d('0.000123457'));
      expect(d('0.00000000000000123456').toDecimalAdaptiveRounding(maxDecimals: 6), d('0.000000000000001235'));
      expect(d('1234.123456789').toDecimalAdaptiveRounding(maxDecimals: 6), d('1234.123457'));
      expect(d('-0.123456789').toDecimalAdaptiveRounding(maxDecimals: 4), d('-0.1235'));
      expect(d('0').toDecimalAdaptiveRounding(), CoreDecimal.zero);
      expect(d('0.0000000000000000001').toDecimalAdaptiveRounding(), CoreDecimal.zero); // Beyond 18-decimal cap

      final sample = d('0.123456789012345678901234');
      report.add(measure('toDecimalAdaptiveRounding', () => sample.toDecimalAdaptiveRounding()));
    });
  });

  group('CoreDecimal string formatting', () {
    test('toString & toJson', () {
      expect(CoreDecimal.zero.toString(), '0');
      expect(d('123.4500').toString(), '123.45');
      expect(d('123.4500').toJson(), '123.45');
      expect(d('0.00050').toString(), '0.0005');
      expect(d('-0.00050').toString(), '-0.0005');
      expect(d('1.2e4').toString(), '12000');

      report.add(measure('toString (CoreDecimal)', () => d('12345.678900').toString()));
    });

    test('toStringAsFixed', () {
      expect(d('12.345').toStringAsFixed(2), '12.35');
      expect(d('12.344').toStringAsFixed(2), '12.34');
      expect(d('12.3').toStringAsFixed(4), '12.3000');
      expect(d('12.6').toStringAsFixed(0), '13');
      expect(d('12.4').toStringAsFixed(0), '12');
      expect(d('-0.1').toStringAsFixed(0), '0');
      expect(d('-12.345').toStringAsFixed(2), '-12.35');
      expect(CoreDecimal.zero.toStringAsFixed(3), '0.000');
      report.add(measure('toStringAsFixed', () => d('12345.6789').toStringAsFixed(2)));
    });
    test('toStringAsPrecision', () {
      expect(CoreDecimal.zero.toStringAsPrecision(1), '0');
      expect(CoreDecimal.zero.toStringAsPrecision(3), '0.00');
      expect(d('123.456').toStringAsPrecision(4), '123.5');
      expect(d('123.456').toStringAsPrecision(6), '123.456');
      expect(d('123.456').toStringAsPrecision(2), '120');
      expect(d('0.001234').toStringAsPrecision(2), '0.0012');
      expect(d('99.9').toStringAsPrecision(2), '100');
      expect(d('-99.9').toStringAsPrecision(2), '-100');
      report.add(measure('toStringAsPrecision', () => d('12345.6789').toStringAsPrecision(6)));
    });
    test('toStringAsExponential', () {
      expect(CoreDecimal.zero.toStringAsExponential(), '0e+0');
      expect(CoreDecimal.zero.toStringAsExponential(2), '0.00e+0');
      expect(d('123.45').toStringAsExponential(), '1e+2');
      expect(d('123.45').toStringAsExponential(2), '1.23e+2');
      expect(d('0.00456').toStringAsExponential(1), '4.6e-3');
      expect(d('9.99').toStringAsExponential(1), '1.0e+1');
      expect(d('-42').toStringAsExponential(1), '-4.2e+1');
      expect(d('1').toStringAsExponential(0), '1e+0');
      report.add(measure('toStringAsExponential', () => d('0.000123456').toStringAsExponential(4)));
    });

    test('toStringAdaptiveRounding handles precision, bounds, and signs', () {
      expect(d('0.123456789012345678901234').toStringAdaptiveRounding(), '0.123456789012345679');
      expect(d('0.000123456789').toStringAdaptiveRounding(maxDecimals: 6), '0.000123457');
      expect(d('0.00000000000000123456').toStringAdaptiveRounding(maxDecimals: 6), '0.000000000000001235');
      expect(d('1234.123456789').toStringAdaptiveRounding(maxDecimals: 6), '1234.123457');
      expect(d('-0.123456789').toStringAdaptiveRounding(maxDecimals: 4), '-0.1235');
      expect(d('0').toStringAdaptiveRounding(), '0');
      expect(d('0.0000000000000000001').toStringAdaptiveRounding(), '0'); // Beyond 18-decimal cap

      final sample = d('0.123456789012345678901234');
      report.add(measure('toStringAdaptiveRounding', () => sample.toStringAdaptiveRounding()));
    });

    test('toStringFormatted handles separators, smartDecimal, min/max decimals, and signs', () {
      // Thousand separators & smartDecimal tiers (>1000 -> 2, >100 -> 4, <=100 -> 6)
      expect(d('1234567.8912').toStringFormatted(), '1,234,567.89');
      expect(d('250.123456').toStringFormatted(), '250.1235');
      expect(d('45.1234567').toStringFormatted(), '45.123457');
      expect(d('-12345.678').toStringFormatted(), '-12,345.68');

      // smartDecimal: false keeps maxDecimals regardless of magnitude
      expect(d('1234567.891234').toStringFormatted(smartDecimal: false), '1,234,567.891234');

      // Tiny fractions (< 1) preserve significant digits
      expect(d('0.000123456789').toStringFormatted(maxDecimals: 6), '0.000123457');

      // minDecimals zero-padding & zero values
      expect(d('1000').toStringFormatted(minDecimals: 2), '1,000.00');
      expect(d('0').toStringFormatted(), '0');
      expect(d('0').toStringFormatted(minDecimals: 2), '0.00');

      final sample = d('1234567.891234');
      report.add(measure('toStringFormatted', () => sample.toStringFormatted()));
    });
  });

  group('Official CoreDecimal Parity to Decimal Tests', () {
    test('tryParse', () {
      expect(CoreDecimal.tryParse('1'), dec('1'));
      expect(CoreDecimal.tryParse('a'), isNull);
    });

    test('string validation', () {
      expect(() => dec('1'), returnsNormally);
      expect(() => dec('-1'), returnsNormally);
      expect(() => dec('1.'), returnsNormally);
      expect(() => dec('1.0'), returnsNormally);
    });

    test('get isInteger', () {
      expect(dec('1').isInteger, isTrue);
      expect(dec('0').isInteger, isTrue);
      expect(dec('-1').isInteger, isTrue);
      expect(dec('-1.0').isInteger, isTrue);
      expect(dec('1.2').isInteger, isFalse);
      expect(dec('-1.21').isInteger, isFalse);
      expect(dec('1.00000').isInteger, isTrue);
      expect(dec('-1.00000').isInteger, isTrue);
    });

    test('inverse', () {
      expect(dec('1').inverse(), dec('1'));
      expect(dec('0.1').inverse(), dec('10'));
      expect(dec('200').inverse(), dec('0.005'));
    });

    test('operator ==(CoreDecimal other)', () {
      expect(dec('1') == dec('1'), isTrue);
      expect(dec('1') == dec('2'), isFalse);
      expect(dec('1') == dec('1.0'), isTrue);
      expect(dec('1') == dec('2.0'), isFalse);
      expect(dec('1') != dec('1'), isFalse);
      expect(dec('1') != dec('2'), isTrue);
    });
    test('toString()', () {
      for (final n in ['0', '1', '-0.1', '-1', '-1.1', '23', '31878018903828899277492024491376690701584023926880.1', '0.05']) {
        expect(dec(n).toString(), n);
      }
      expect(dec('0.000').toString(), '0');
      expect(dec('-0.000').toString(), '0');
      expect((dec('1.2') - dec('1.2')).toString(), '0');
      expect(dec('1.000').toString(), '1');
      expect(dec('-1.000').toString(), '-1');
      expect((dec('1') / dec('3')).toString(), '0.333333333333333333');
      expect(dec('9.9').toString(), '9.9');
      expect(
        (dec('1.0000000000000000000000000000000000000000000000001') * dec('1.0000000000000000000000000000000000000000000000001'))
            .toString(),
        '1.00000000000000000000000000000000000000000000000020000000000000000000000000000000000000000000000001',
      );
      expect(dec('0.0500').toString(), '0.05');
    });

    test('compareTo(CoreDecimal other)', () {
      expect(dec('1').compareTo(dec('1')), 0);
      expect(dec('1').compareTo(dec('1.0')), 0);
      expect(dec('1').compareTo(dec('1.1')), -1);
      expect(dec('1').compareTo(dec('0.9')), 1);
    });
    test('operator +(CoreDecimal other)', () {
      expect(dec('1') + dec('1'), dec('2'));
      expect(dec('1.1') + dec('1'), dec('2.1'));
      expect(dec('1.1') + dec('0.9'), dec('2'));
      expect(
        dec('31878018903828899277492024491376690701584023926880.0') + dec('0.9'),
        dec('31878018903828899277492024491376690701584023926880.9'),
      );
      expect(dec('0.000325') + dec('0'), dec('0.000325'));
      expect(dec('0') + dec('0.000325'), dec('0.000325'));
      expect(dec('0.000325') + CoreDecimal.zero, dec('0.000325'));
      expect(CoreDecimal.zero + dec('0.000325'), dec('0.000325'));
      expect(dec('0.000325') + dec('0.0000000000'), dec('0.000325'));
      expect(dec('0.0000000000') + dec('0.000325'), dec('0.000325'));
    });
    test('operator -(CoreDecimal other)', () {
      expect(dec('1') - dec('1'), dec('0'));
      expect(dec('1.1') - dec('1'), dec('0.1'));
      expect(dec('0.1') - dec('1.1'), dec('-1'));
      expect(
        dec('31878018903828899277492024491376690701584023926880.0') - dec('0.9'),
        dec('31878018903828899277492024491376690701584023926879.1'),
      );
    });
    test('operator *(CoreDecimal other)', () {
      expect(dec('1') * dec('1'), dec('1'));
      expect(dec('1.1') * dec('1'), dec('1.1'));
      expect(dec('1.1') * dec('0.1'), dec('0.11'));
      expect(dec('1.1') * dec('0'), dec('0'));
      expect(
        dec('31878018903828899277492024491376690701584023926880.0') * dec('10'),
        dec('318780189038288992774920244913766907015840239268800'),
      );
    });

    test('operator %(CoreDecimal other)', () {
      expect(dec('2') % dec('1'), dec('0'));
      expect(dec('0') % dec('1'), dec('0'));
      expect(dec('8.9') % dec('1.1'), dec('0.1'));
      expect(dec('-1.2') % dec('0.5'), dec('0.3'));
      expect(dec('-1.2') % dec('-0.5'), dec('0.3'));
      expect(dec('1e1') % dec('0.3'), dec('0.1'));
      expect(dec('0.3') % dec('1e1'), dec('0.3'));
    });
    test('operator /(CoreDecimal other)', () {
      expect(() => dec('1') / dec('0'), throwsUnsupportedError);
      expect(dec('1') / dec('1'), dec('1'));
      expect(dec('1.1') / dec('1'), dec('1.1'));
      expect(dec('1.1') / dec('0.1'), dec('11'));
      expect(dec('0') / dec('0.2315'), dec('0'));
      expect(
        dec('31878018903828899277492024491376690701584023926880.0') / dec('10'),
        dec('3187801890382889927749202449137669070158402392688'),
      );
    });
    test('operator ~/(CoreDecimal other)', () {
      expect(() => dec('1') ~/ dec('0'), throwsUnsupportedError);
      expect(dec('3') ~/ dec('2'), BigInt.from(1));
      expect(dec('1.1') ~/ dec('1'), BigInt.from(1));
      expect(dec('1.1') ~/ dec('0.1'), BigInt.from(11));
      expect(dec('0') ~/ dec('0.2315'), BigInt.from(0));
    });

    test('operator -()', () {
      expect(-dec('1'), dec('-1'));
      expect(-dec('-1'), dec('1'));
    });
    test('remainder(CoreDecimal other)', () {
      expect(dec('2').remainder(dec('1')), dec('0'));
      expect(dec('0').remainder(dec('1')), dec('0'));
      expect(dec('8.9').remainder(dec('1.1')), dec('0.1'));
      expect(dec('-1.2').remainder(dec('0.5')), dec('-0.2'));
      expect(dec('-1.2').remainder(dec('-0.5')), dec('-0.2'));
    });
    test('operator <(CoreDecimal other)', () {
      expect(dec('1') < dec('1'), isFalse);
      expect(dec('1') < dec('1.0'), isFalse);
      expect(dec('1') < dec('1.1'), isTrue);
      expect(dec('1') < dec('0.9'), isFalse);
    });
    test('operator <=(CoreDecimal other)', () {
      expect(dec('1') <= dec('1'), isTrue);
      expect(dec('1') <= dec('1.0'), isTrue);
      expect(dec('1') <= dec('1.1'), isTrue);
      expect(dec('1') <= dec('0.9'), isFalse);
    });
    test('operator >(CoreDecimal other)', () {
      expect(dec('1') > dec('1'), isFalse);
      expect(dec('1') > dec('1.0'), isFalse);
      expect(dec('1') > dec('1.1'), isFalse);
      expect(dec('1') > dec('0.9'), isTrue);
    });
    test('operator >=(CoreDecimal other)', () {
      expect(dec('1') >= dec('1'), isTrue);
      expect(dec('1') >= dec('1.0'), isTrue);
      expect(dec('1') >= dec('1.1'), isFalse);
      expect(dec('1') >= dec('0.9'), isTrue);
    });
    test('abs()', () {
      expect(dec('-1.49').abs(), dec('1.49'));
      expect(dec('1.498').abs(), dec('1.498'));
    });
    test('signum', () {
      expect(dec('-1.49').sign, -1);
      expect(dec('1.49').sign, 1);
      expect(dec('0').sign, 0);
    });
    group('floor()', () {
      test('without scale', () {
        expect(dec('1').floor(), dec('1'));
        expect(dec('-1').floor(), dec('-1'));
        expect(dec('1.49').floor(), dec('1'));
        expect(dec('-1.49').floor(), dec('-2'));
      });
      test('with positive scale', () {
        expect(dec('1').floor(scale: 1), dec('1'));
        expect(dec('-1').floor(scale: 1), dec('-1'));
        expect(dec('1.49').floor(scale: 1), dec('1.4'));
        expect(dec('-1.49').floor(scale: 1), dec('-1.5'));
      });
      test('with negative scale', () {
        expect(dec('1').floor(scale: -1), dec('0'));
        expect(dec('-1').floor(scale: -1), dec('-10'));
        expect(dec('14.9').floor(scale: -1), dec('10'));
        expect(dec('-14.9').floor(scale: -1), dec('-20'));
      });
    });
    group('ceil()', () {
      test('without scale', () {
        expect(dec('1').ceil(), dec('1'));
        expect(dec('-1').ceil(), dec('-1'));
        expect(dec('-1.49').ceil(), dec('-1'));
        expect(dec('1.49').ceil(), dec('2'));
      });
      test('with positive scale', () {
        expect(dec('1').ceil(scale: 1), dec('1'));
        expect(dec('-1').ceil(scale: 1), dec('-1'));
        expect(dec('-1.49').ceil(scale: 1), dec('-1.4'));
        expect(dec('1.49').ceil(scale: 1), dec('1.5'));
      });
      test('with negative scale', () {
        expect(dec('1').ceil(scale: -1), dec('10'));
        expect(dec('-1').ceil(scale: -1), dec('0'));
        expect(dec('-14.9').ceil(scale: -1), dec('-10'));
        expect(dec('14.9').ceil(scale: -1), dec('20'));
      });
    });
    group('round()', () {
      test('without scale', () {
        expect(dec('1.4999').round(), dec('1'));
        expect(dec('2.5').round(), dec('3'));
        expect(dec('-2.51').round(), dec('-3'));
        expect(dec('-2').round(), dec('-2'));
      });
      test('with positive scale', () {
        expect(dec('1.4999').round(scale: 1), dec('1.5'));
        expect(dec('2.5').round(scale: 1), dec('2.5'));
        expect(dec('-2.51').round(scale: 1), dec('-2.5'));
        expect(dec('-2').round(scale: 1), dec('-2'));
      });
      test('with negative scale', () {
        expect(dec('1.4999').round(scale: -1), dec('0'));
        expect(dec('12.5').round(scale: -1), dec('10'));
        expect(dec('-25.1').round(scale: -1), dec('-30'));
        expect(dec('-24').round(scale: -1), dec('-20'));
      });
    });
    group('truncate()', () {
      test('without scale', () {
        expect(dec('1.4999').truncate(), dec('1'));
        expect(dec('2.5').truncate(), dec('2'));
        expect(dec('-2.51').truncate(), dec('-2'));
        expect(dec('-2').truncate(), dec('-2'));
      });
      test('with positive scale', () {
        expect(dec('1.4999').truncate(scale: 1), dec('1.4'));
        expect(dec('2.5').truncate(scale: 1), dec('2.5'));
        expect(dec('-2.51').truncate(scale: 1), dec('-2.5'));
        expect(dec('-2').truncate(scale: 1), dec('-2'));
      });
      test('with negative scale', () {
        expect(dec('1.4999').truncate(scale: -1), dec('0'));
        expect(dec('12.5').truncate(scale: -1), dec('10'));
        expect(dec('-25.1').truncate(scale: -1), dec('-20'));
        expect(dec('-24').truncate(scale: -1), dec('-20'));
      });
    });
    test('shift()', () {
      expect(dec('123.4567').shift(0), dec('123.4567'));
      expect(dec('123.4567').shift(1), dec('1234.567'));
      expect(dec('123.4567').shift(2), dec('12345.67'));
      expect(dec('123.4567').shift(6), dec('123456700'));
      expect(dec('123.4567').shift(-1), dec('12.34567'));
      expect(dec('123.4567').shift(-2), dec('1.234567'));
      expect(dec('123.4567').shift(-3), dec('0.1234567'));
    });
    test('clamp(CoreDecimal lowerLimit, CoreDecimal upperLimit)', () {
      expect(dec('2.51').clamp(dec('1'), dec('3')), dec('2.51'));
      expect(dec('2.51').clamp(dec('2.6'), dec('3')), dec('2.6'));
      expect(dec('2.51').clamp(dec('1'), dec('2.5')), dec('2.5'));
    });
    test('toBigInt()', () {
      expect(dec('2.51').toBigInt(), BigInt.from(2));
      expect(dec('-2.51').toBigInt(), BigInt.from(-2));
      expect(dec('-2').toBigInt(), BigInt.from(-2));
    });
    test('toDouble()', () {
      expect(dec('2.51').toDouble(), 2.51);
      expect(dec('-2.51').toDouble(), -2.51);
      expect(dec('-2').toDouble(), -2.0);
      expect(dec('0.9360953686036907').toDouble(), 0.9360953686036907);
      expect(dec('-9.593198765472279').toDouble(), -9.593198765472279);
      expect(dec('44368038.79009343242834').toDouble(), 44368038.79009343);
      expect(dec('1.${'0' * 400}').toDouble(), 1.0);
      expect(dec('0.${'0' * 400}1').toDouble(), 0.0);
      expect(dec('1e400').toDouble(), double.infinity);
      expect(dec('-1e400').toDouble(), double.negativeInfinity);
      expect((dec('1') / dec('3')).toDecimal(scaleOnInfinitePrecision: 400).toDouble(), 1 / 3);
    });
    test('precision', () {
      expect(dec('100').precision, 3);
      expect(dec('10000').precision, 5);
      expect(dec('-10000').precision, 5);
      expect(dec('1e5').precision, 6);
      expect(dec('100.000').precision, 3);
      expect(dec('100.1').precision, 4);
      expect(dec('100.0000001').precision, 10);
      expect(dec('-100.0000001').precision, 10);
      expect(dec('100.000000000000000000000000000001').precision, 33);
      expect(dec('0').precision, 1);
      expect(dec('0.10').precision, 2);
      expect(dec('0.00').precision, 1);
      expect(dec('0.1').precision, 2);
      expect(dec('0.01').precision, 3);
      expect(dec('-0.01').precision, 3);
    });
    test('scale', () {
      expect(dec('100').scale, 0);
      expect(dec('10000').scale, 0);
      expect(dec('100.000').scale, 0);
      expect(dec('100.1').scale, 1);
      expect(dec('100.0000001').scale, 7);
      expect(dec('-100.0000001').scale, 7);
      expect(dec('100.000000000000000000000000000001').scale, 30);
    });
    test('toStringAsFixed(int fractionDigits)', () {
      for (final n in [0, 1, 23, 2.2, 2.499999, 2.5, 2.7, 1.235]) {
        for (final p in [0, 1, 5, 10]) {
          expect(dec(n.toString()).toStringAsFixed(p), n.toStringAsFixed(p));
        }
      }
      expect(dec('19').toStringAsFixed(5), '19.00000');
    });
    test('toStringAsExponential(int fractionDigits)', () {
      expect(dec('0').toStringAsExponential(0), '0e+0');
      for (final n in [0, 1, 23, 2.2, 2.499999, 2.5, 2.7, 1.235, -1.2, -0.02]) {
        for (final p in [1, 5, 10]) {
          expect(dec(n.toString()).toStringAsExponential(p), n.toStringAsExponential(p));
        }
      }
      // issue https://github.com/a14n/dart-decimal/issues/48
      expect(dec('1.7976931348623157e+310').toStringAsExponential(10), '1.7976931349e+310');
      // issue https://github.com/a14n/dart-decimal/issues/74
      expect(dec('9.9999e+7').toStringAsExponential(2), '1.00e+8');
    });
    test('toStringAsPrecision(int precision)', () {
      expect(dec('0').toStringAsPrecision(1), '0');
      expect(dec('0').toStringAsPrecision(5), '0.0000');
      expect(dec('0').toStringAsPrecision(10), '0.000000000');
      expect(dec('1').toStringAsPrecision(1), '1');
      expect(dec('1').toStringAsPrecision(5), '1.0000');
      expect(dec('1').toStringAsPrecision(10), '1.000000000');
      expect(dec('23').toStringAsPrecision(1), '20');
      expect(dec('23').toStringAsPrecision(5), '23.000');
      expect(dec('23').toStringAsPrecision(10), '23.00000000');
      expect(dec('2.2').toStringAsPrecision(1), '2');
      expect(dec('2.2').toStringAsPrecision(5), '2.2000');
      expect(dec('2.2').toStringAsPrecision(10), '2.200000000');
      expect(dec('2.499999').toStringAsPrecision(1), '2');
      expect(dec('2.499999').toStringAsPrecision(5), '2.5000');
      expect(dec('2.499999').toStringAsPrecision(10), '2.499999000');
      expect(dec('2.5').toStringAsPrecision(1), '3');
      expect(dec('2.5').toStringAsPrecision(5), '2.5000');
      expect(dec('2.5').toStringAsPrecision(10), '2.500000000');
      expect(dec('2.7').toStringAsPrecision(1), '3');
      expect(dec('2.7').toStringAsPrecision(5), '2.7000');
      expect(dec('2.7').toStringAsPrecision(10), '2.700000000');
      expect(dec('1.235').toStringAsPrecision(1), '1');
      expect(dec('1.235').toStringAsPrecision(5), '1.2350');
      expect(dec('1.235').toStringAsPrecision(10), '1.235000000');
      // Rounding that carries into a new power of 10 must keep exactly
      // `precision` significant digits (no extra trailing digit).
      expect(dec('9.99').toStringAsPrecision(2), '10');
      expect(dec('9.96').toStringAsPrecision(2), '10');
      expect(dec('999.999').toStringAsPrecision(4), '1000');
      expect(dec('0.9999').toStringAsPrecision(3), '1.00');
    });
    test('issue #13', () {
      expect(CoreDecimal.parse('21.962962546543768').toString(), '21.962962546543768');
    });
    test('zero', () {
      expect(CoreDecimal.zero, CoreDecimal.fromInt(0));
    });
    test('one', () {
      expect(CoreDecimal.one, CoreDecimal.fromInt(1));
    });
    test('ten', () {
      expect(CoreDecimal.ten, CoreDecimal.fromInt(10));
    });
    test('pow', () {
      expect(dec('100').pow(0), dec('1'));
      expect(dec('100').pow(1), dec('100'));
      expect(dec('100').pow(2), dec('10000'));
      expect(dec('100').pow(-1), dec('0.01'));
      expect(dec('100').pow(-2), dec('0.0001'));
      expect(dec('0.1').pow(0), dec('1'));
      expect(dec('0.1').pow(1), dec('0.1'));
      expect(dec('0.1').pow(2), dec('0.01'));
      expect(dec('0.1').pow(-1), dec('10'));
      expect(dec('0.1').pow(-2), dec('100'));
      expect(dec('-1').pow(0), dec('1'));
      expect(dec('-1').pow(1), dec('-1'));
      expect(dec('-1').pow(2), dec('1'));
      expect(dec('-1').pow(-1), dec('-1'));
      expect(dec('-1').pow(-2), dec('1'));
    });

    test('fromJson', () async {
      expect(CoreDecimal.fromJson('1'), CoreDecimal.one);
      expect(() => CoreDecimal.fromJson('-1'), returnsNormally);
      expect(() => CoreDecimal.fromJson('1.'), returnsNormally);
      expect(() => CoreDecimal.fromJson('1.0'), returnsNormally);
    });
    test('toJson', () {
      const encoder = JsonEncoder();
      expect(
        encoder.convert({'zero': CoreDecimal.zero, 'one': CoreDecimal.one}),
        '{'
        '"zero":"${CoreDecimal.zero}",'
        '"one":"${CoreDecimal.one}"'
        '}',
      );
    });

    test('finite precision and bounded scale on division', () {
      // Terminating values preserve exact precision without throwing or hanging
      for (final value in [dec('100'), dec('100.100'), dec('1') / dec('5'), dec('0.00000000000000000000001')]) {
        expect(() => value.toString(), returnsNormally);
        expect(value.scale <= 23, isTrue);
      }

      // Non-terminating division stays bounded to the requested scale (never infinite)
      final repeating = dec('1').divide(dec('3'), scale: 18);
      expect(repeating.scale, 18);
      expect(repeating.toString(), '0.333333333333333333');
    });

    test('division precision and truncation parity', () {
      CoreDecimal div(int numerator, int denominator, {int scale = 18}) =>
          CoreDecimal.fromInt(numerator).divide(CoreDecimal.fromInt(denominator), scale: scale);

      expect(div(1, 1), dec('1'));
      expect(div(1, 3, scale: 1), dec('0.3'));
      // Finite base-10 fraction (0.25) preserves full precision even when scale is 1
      expect(div(1, 4, scale: 1), dec('0.25'));
    });

    test('negative ties round away from zero', () {
      expect(CoreDecimal.parse('-2.5').round(), CoreDecimal.fromInt(-3));
      expect(CoreDecimal.parse('2.5').round(), CoreDecimal.fromInt(3));
      expect(CoreDecimal.parse('-3.5').round(), CoreDecimal.fromInt(-4));
    });

    test('ties at negative scale', () {
      expect(CoreDecimal.fromInt(25).round(scale: -1), CoreDecimal.fromInt(30));
      expect(CoreDecimal.fromInt(-25).round(scale: -1), CoreDecimal.fromInt(-30));
      expect(CoreDecimal.fromInt(120).round(scale: -2), CoreDecimal.fromInt(100));
    });

    test('scale at or beyond precision is a no-op', () {
      final d = CoreDecimal.parse('1.23');
      expect(d.round(scale: 2), d);
      expect(d.round(scale: 5), d);
      expect(d.floor(scale: 5), d);
      expect(d.ceil(scale: 5), d);
      expect(d.truncate(scale: 5), d);
    });

    test('floor and ceil directions on negatives', () {
      expect(CoreDecimal.parse('-1.1').floor(), CoreDecimal.fromInt(-2));
      expect(CoreDecimal.parse('-1.1').ceil(), CoreDecimal.fromInt(-1));
      expect(CoreDecimal.parse('-1.1').truncate(), CoreDecimal.fromInt(-1));
    });
  });
}
