import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/core/utils.dart';

import '../../support/performance.dart';

void main() {
  group('Utils decimal formatting', () {
    test('formats smart decimals and short currencies', () {
      expect(Utils.formatSmartDecimal(Decimal.zero), '0');
      expect(Utils.formatSmartDecimal(d('65000')), '65,000');
      expect(Utils.formatSmartDecimal(d('0.0012345'), maxDecimals: 6), '0.0012345');
      expect(Utils.formatSmartDouble(double.nan), 'NaN');
      expect(Utils.formatShortCurrency(d('1250000000000')), '1.25T');
      expect(Utils.formatShortCurrency(d('1250000')), '1.25M');
      expect(Utils.formatShortCurrency(d('125000')), '125K');
      expect(Utils.formatShortCurrency(d('125')), '125');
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

    test('normalizes fractal decimals to 18 places', () {
      expect(Utils.sanitizeFractalDecimal(d('0.123456789012345678901234')), d('0.123456789012345679'));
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
        measure(
          'sanitizeFractalDecimal',
          () => Utils.sanitizeFractalDecimal(d('0.123456789012345678901234')),
          warmups: 20,
          repetitions: 200,
        ),
        measure('sanitizeTimestamp', () => Utils.sanitizeTimestamp(1700000000000000), warmups: 20, repetitions: 200),
        measure('timestampToFormattedDate', () => Utils.timestampToFormattedDate(timestamp), warmups: 20, repetitions: 200),
        measure('dateToTimeStamp', () => Utils.dateToTimestamp(date), warmups: 20, repetitions: 200),
      ];
      
      reportPerformance('Core utils performance', reports);
    });
  });
}

Decimal d(String value) => Decimal.parse(value);
