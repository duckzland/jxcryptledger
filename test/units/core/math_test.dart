import 'package:decimal/decimal.dart';
import 'package:jxledger/core/math.dart';
import 'package:test/test.dart';

import '../../support/performance.dart';
import '../../support/units.dart';

void main() {
  group('SafeMath sanity checks', () {
    test('Addition exact', () {
      expect(Math.add(1.23456789, 0.00000011).toString(), '1.234568');
      expect(Math.add(d('1.23456789'), d('0.00000011')), d('1.234568'));
    });

    test('Subtraction simple & precise', () {
      expect(Math.subtract(3.8, 1.8).toString(), '2.0');
      expect(Math.subtract(3.8, 1.88888888).toString(), '1.91111112');
      expect(Math.subtract(d('3.8'), d('1.8')), d('2'));
      expect(Math.subtract(d('3.8'), d('1.88888888')), d('1.91111112'));
    });

    test('Multiplication', () {
      expect(Math.multiply(0.00008, 1000000.0).toString(), '80.0');
      expect(Math.multiply(d('0.00008'), d('1000000')), d('80'));
    });

    test('Division & divide-by-zero', () {
      expect(Math.divide(3.8, 1.8).toString().startsWith('2.111111'), isTrue);
      expect(Math.divide(1.23456789, 0.1).toString(), '12.3456789');
      expect(Math.divide(10.0, 0.0), 0.0);

      expect(Math.divide(d('3.8'), d('1.8')).toString().startsWith('2.111111'), isTrue);
      expect(Math.divide(d('1.23456789'), d('0.1')), d('12.3456789'));
      expect(Math.divide(d('1'), d('3'), scale: 4), d('0.3333'));
      expect(Math.divide(d('10'), Decimal.zero), Decimal.zero);
    });

    test('Unsupported types', () {
      expect(() => Math.add(1, 2), throwsArgumentError);
    });
  });

  group('SafeMath weird edge cases', () {
    test('Tiny subtraction near zero', () {
      // Need Decimal help to get the correct string representation of the result
      expect(d(Math.subtract(0.00000001, 0.000000009).toString()).toString(), "0.000000001");
    });

    test('Huge addition', () {
      // Add two massive values
      expect(Math.add(999999999999.99999999, 0.00000001).toString(), "1000000000000.0");
    });

    test('Multiplication with extreme scale', () {
      // Multiply tiny by huge
      expect(Math.multiply(0.0000000000000001, 10000000000000000.0).toString(), "1.0");
    });

    test('Division with repeating decimal', () {
      // The result isnt 100% accurate as it will be rounded to 18 decimals
      expect(Math.divide(1.0, 3.0).toString(), "0.3333333333333333");
    });

    test('Division with irrational-like ratio exact', () {
      // The result isnt 100% accurate as it will be rounded to 18 decimals
      expect(Math.divide(22.0, 7.0).toString(), "3.142857142857143");
    });

    test('Subtraction with many decimals exact', () {
      // The result isnt 100% accurate as it will be rounded to 18 decimals
      expect(Math.subtract(123456789.123456789, 0.000000001).toString(), "123456789.12345679");
    });

    test('Addition of scientific notation doubles', () {
      // Doubles expressed in scientific notation
      expect(Math.add(8.0e-5, 2.0e-5).toString(), "0.0001");
    });
  });

  group('Crypto Math: Bitcoin (8 decimals)', () {
    test('1 BTC = 100,000,000 satoshis', () {
      expect(Math.multiply(1.0, 100000000.0).toString(), "100000000.0");
    });

    test('0.00000001 BTC = 1 satoshi', () {
      expect(Math.multiply(0.00000001, 100000000.0).toString(), "1.0");
    });

    test('Subtracting satoshis exact', () {
      // Need Decimal help to get the correct string representation of the result
      expect(d(Math.subtract(0.00000002, 0.00000001).toString()).toString(), "0.00000001");
    });

    test('Division: split 1 BTC among 3 people', () {
      final share = Math.divide(1.0, 3.0, scale: 8);
      expect(share.toString(), "0.33333333"); // 8‑decimal precision
    });
  });

  group('Crypto Math: Ethereum (18 decimals)', () {
    test('1 ETH = 1e18 wei', () {
      final wei = Math.multiply(1.0, 1000000000000000000.0);
      expect(wei.toString(), "1000000000000000000.0");
    });

    test('0.000000000000000001 ETH = 1 wei', () {
      final wei = Math.multiply(0.000000000000000001, 1000000000000000000.0);
      expect(wei.toString(), "1.0");
    });

    test('Subtracting wei exact', () {
      // Need Decimal help to get the correct string representation of the result
      expect(d(Math.subtract(0.000000000000000002, 0.000000000000000001).toString()).toString(), "0.000000000000000001");
    });

    test('Division: split 1 ETH among 7 people exact', () {
      // The result isnt 100% accurate as it will be rounded to 18 decimals
      expect(Math.divide(1.0, 7.0).toString(), "0.14285714285714285");
    });
  });

  test('Performance Reports', () async {
    final d1 = Decimal.parse('1.0');
    final dLarge = Decimal.parse('100000000.0');
    final dTiny2 = Decimal.parse('0.000000000000000002');
    final dTiny1 = Decimal.parse('0.000000000000000001');
    final d7 = Decimal.parse('7.0');
    final dSmall1 = Decimal.parse('0.00008');
    final dSmall2 = Decimal.parse('0.00002');

    reportPerformance('Core Math (double)', [
      measure('multiply (double)', () => Math.multiply(1.0, 100000000.0), warmups: 20, repetitions: 200),
      measure('subtract (double)', () => Math.subtract(0.000000000000000002, 0.000000000000000001), warmups: 20, repetitions: 200),
      measure('divide (double)', () => Math.divide(1.0, 7.0), warmups: 20, repetitions: 200),
      measure('add (double)', () => Math.add(8.0e-5, 2.0e-5), warmups: 20, repetitions: 200),
    ]);

    reportPerformance('Core Math (Decimal)', [
      measure('multiply (Decimal)', () => Math.multiply(d1, dLarge), warmups: 20, repetitions: 200),
      measure('subtract (Decimal)', () => Math.subtract(dTiny2, dTiny1), warmups: 20, repetitions: 200),
      measure('divide (Decimal)', () => Math.divide(d1, d7), warmups: 20, repetitions: 200),
      measure('add (Decimal)', () => Math.add(dSmall1, dSmall2), warmups: 20, repetitions: 200),
    ]);
  });
}
