import 'package:flutter_test/flutter_test.dart';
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
