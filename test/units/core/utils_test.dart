import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/core/utils.dart';

import '../../support/performance.dart';
import '../../support/units.dart';

void main() {
  group('Utils decimal formatting', () {
    test('formats smart decimals', () {
      expect(Utils.formatSmartDecimal(Decimal.zero), '0');
      expect(Utils.formatSmartDecimal(d('65000')), '65,000');
      expect(Utils.formatSmartDecimal(d('0.0012345'), maxDecimals: 6), '0.0012345');
      expect(Utils.formatSmartDouble(double.nan), 'NaN');
    });

    test('formats short currency across tiers and boundaries', () {
      expect(Utils.formatShortCurrency(d('1250000000000')), '1.25T');
      expect(Utils.formatShortCurrency(d('1250000000')), '1.25B');
      expect(Utils.formatShortCurrency(d('1250000')), '1.25M');
      expect(Utils.formatShortCurrency(d('125000')), '125K');
      expect(Utils.formatShortCurrency(d('125')), '125');
      expect(Utils.formatShortCurrency(d('1000')), '1K');
      expect(Utils.formatShortCurrency(d('999.999')), '1000');
      expect(Utils.formatShortCurrency(d('1255000')), '1.26M');
      expect(Utils.formatShortCurrency(d('125.456')), '125.46');
      expect(Utils.formatShortCurrency(d('-1250000')), '-1.25M');
      expect(Utils.formatShortCurrency(d('0')), '0');
    });

    test('sanitizes numbers and parses decimal objects', () {
      expect(Utils.sanitizeNumber(' BTC 1,234.50 USD '), '1234.50');
      expect(Utils.parseDecimal('bad', fallback: d('7')), d('7'));
      expect(Utils.parseDecimal(''), d('0'));
      expect(Utils.parseDecimalFromObject(d('1.25')), d('1.25'));
      expect(Utils.parseDecimalFromObject('1.25'), d('1.25'));
      expect(Utils.parseDecimalFromObject(1.25), d('1.25'));
      expect(Utils.parseDecimalFromObject(null, fallback: d('9')), d('9'));
    });

    test('sanitizeFractalDecimal handles precision, bounds, and signs', () {
      expect(Utils.sanitizeFractalDecimal(d('0.123456789012345678901234')), d('0.123456789012345679'));
      expect(Utils.sanitizeFractalDecimal(d('0.000123456789'), maxDecimals: 6), d('0.000123457'));
      expect(Utils.sanitizeFractalDecimal(d('0.00000000000000123456'), maxDecimals: 6), d('0.000000000000001235'));
      expect(Utils.sanitizeFractalDecimal(d('1234.123456789'), maxDecimals: 6), d('1234.123457'));
      expect(Utils.sanitizeFractalDecimal(d('-0.123456789'), maxDecimals: 4), d('-0.1235'));
      expect(Utils.sanitizeFractalDecimal(d('0')), d('0'));
    });
  });

  group('Utils timestamps', () {
    test('sanitizes seconds, milliseconds, and microseconds', () {
      expect(Utils.sanitizeTimestamp(1700000000), 1700000000000000);
      expect(Utils.sanitizeTimestamp(1700000000000), 1700000000000000);
      expect(Utils.sanitizeTimestamp(1700000000000000), 1700000000000000);
    });

    test('converts timestamps to formatted dates', () {
      final timestamp = DateTime(2026, 12, 2).toUtc().microsecondsSinceEpoch;
      expect(Utils.timestampToFormattedDate(timestamp), '02/12/2026');
    });

    test('dateToTimestamp merges local calendar fields with time', () {
      final date = DateTime(2026, 12, 2);
      final timestamp = Utils.dateToTimestamp(date);
      final converted = DateTime.fromMicrosecondsSinceEpoch(timestamp, isUtc: true).toLocal();
      expect(converted.year, 2026);
      expect(converted.month, 12);
      expect(converted.day, 2);
    });
  });

  test('Performance Reports', () {
    final date = DateTime(2026, 12, 2);
    final timestamp = Utils.dateToTimestamp(date);

    final reports = [
      measure('formatSmartDecimal', () => Utils.formatSmartDecimal(d('65000')), warmups: 20, repetitions: 200),
      measure('formatSmartDouble', () => Utils.formatSmartDouble(double.nan), warmups: 20, repetitions: 200),
      measure('formatShortCurrency', () => Utils.formatShortCurrency(d('1250000000000')), warmups: 20, repetitions: 200),
      measure('sanitizeNumber', () => Utils.sanitizeNumber(' BTC 1,234.50 USD '), warmups: 20, repetitions: 200),
      measure('parseDecimal', () => Utils.parseDecimal('bad', fallback: d('7')), warmups: 20, repetitions: 200),
      measure('parseDecimalFromObject', () => Utils.parseDecimalFromObject(d('1.25')), warmups: 20, repetitions: 200),
      measure('sanitizeFractalDecimal', () => Utils.sanitizeFractalDecimal(d('0.123456789012345678901234')), warmups: 20, repetitions: 200),
      measure('sanitizeTimestamp', () => Utils.sanitizeTimestamp(1700000000000000), warmups: 20, repetitions: 200),
      measure('timestampToFormattedDate', () => Utils.timestampToFormattedDate(timestamp), warmups: 20, repetitions: 200),
      measure('dateToTimeStamp', () => Utils.dateToTimestamp(date), warmups: 20, repetitions: 200),
    ];

    reportPerformance('Core utils performance', reports);
  });
}
