import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/core/decimal.dart';
import 'package:jxledger/core/utils.dart';

import '../../support/performance.dart';
import '../../support/units.dart';

void main() {
  final List<PerformanceResult> report = [];

  tearDownAll(() {
    if (report.isNotEmpty) {
      reportPerformance('Core Utils Test', report);
    }
  });

  group('Utils decimal formatting', () {
    test('formats smart decimals', () {
      expect(CoreUtils.formatSmartDecimal(CoreDecimal.zero), '0');
      expect(CoreUtils.formatSmartDecimal(d('65000')), '65,000');
      expect(CoreUtils.formatSmartDecimal(d('0.0012345'), maxCoreDecimals: 6), '0.0012345');

      report.add(measure('formatSmartDecimal', () => CoreUtils.formatSmartDecimal(d('65000'))));
    });

    test('formats short currency across tiers and boundaries', () {
      expect(CoreUtils.formatShortCurrency(d('1250000000000')), '1.25T');
      expect(CoreUtils.formatShortCurrency(d('1250000000')), '1.25B');
      expect(CoreUtils.formatShortCurrency(d('1250000')), '1.25M');
      expect(CoreUtils.formatShortCurrency(d('125000')), '125K');
      expect(CoreUtils.formatShortCurrency(d('125')), '125');
      expect(CoreUtils.formatShortCurrency(d('1000')), '1K');
      expect(CoreUtils.formatShortCurrency(d('999.999')), '1000');
      expect(CoreUtils.formatShortCurrency(d('1255000')), '1.26M');
      expect(CoreUtils.formatShortCurrency(d('125.456')), '125.46');
      expect(CoreUtils.formatShortCurrency(d('-1250000')), '-1.25M');
      expect(CoreUtils.formatShortCurrency(d('0')), '0');

      report.add(measure('formatShortCurrency', () => CoreUtils.formatShortCurrency(d('1250000000000'))));
    });

    test('sanitizes numbers and parses decimal objects', () {
      expect(CoreUtils.sanitizeNumber(' BTC 1,234.50 USD '), '1234.50');
      expect(CoreUtils.parseDecimal('bad', fallback: d('7')), d('7'));
      expect(CoreUtils.parseDecimal(''), d('0'));

      report.add(measure('sanitizeNumber', () => CoreUtils.sanitizeNumber(' BTC 1,234.50 USD ')));
    });

    test('sanitizeFractalDecimal handles precision, bounds, and signs', () {
      expect(CoreUtils.sanitizeFractalDecimal(d('0.123456789012345678901234')), d('0.123456789012345679'));
      expect(CoreUtils.sanitizeFractalDecimal(d('0.000123456789'), maxCoreDecimals: 6), d('0.000123457'));
      expect(CoreUtils.sanitizeFractalDecimal(d('0.00000000000000123456'), maxCoreDecimals: 6), d('0.000000000000001235'));
      expect(CoreUtils.sanitizeFractalDecimal(d('1234.123456789'), maxCoreDecimals: 6), d('1234.123457'));
      expect(CoreUtils.sanitizeFractalDecimal(d('-0.123456789'), maxCoreDecimals: 4), d('-0.1235'));
      expect(CoreUtils.sanitizeFractalDecimal(d('0')), d('0'));

      report.add(measure('sanitizeFractalDecimal', () => CoreUtils.sanitizeFractalDecimal(d('0.123456789012345678901234'))));
    });
  });

  group('Utils timestamps', () {
    test('sanitizes seconds, milliseconds, and microseconds', () {
      expect(CoreUtils.sanitizeTimestamp(1700000000), 1700000000000000);
      expect(CoreUtils.sanitizeTimestamp(1700000000000), 1700000000000000);
      expect(CoreUtils.sanitizeTimestamp(1700000000000000), 1700000000000000);

      report.add(measure('sanitizeTimestamp', () => CoreUtils.sanitizeTimestamp(1700000000)));
    });

    test('converts timestamps to formatted dates', () {
      final timestamp = DateTime(2026, 12, 2).toUtc().microsecondsSinceEpoch;
      expect(CoreUtils.timestampToFormattedDate(timestamp), '02/12/2026');

      report.add(measure('timestampToFormattedDate', () => CoreUtils.timestampToFormattedDate(timestamp)));
    });

    test('dateToTimestamp merges local calendar fields with time', () {
      final date = DateTime(2026, 12, 2);
      final timestamp = CoreUtils.dateToTimestamp(date);
      final converted = DateTime.fromMicrosecondsSinceEpoch(timestamp, isUtc: true).toLocal();
      expect(converted.year, 2026);
      expect(converted.month, 12);
      expect(converted.day, 2);

      report.add(measure('dateToTimestamp', () => CoreUtils.dateToTimestamp(date)));
    });
  });
}
