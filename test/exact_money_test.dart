import 'package:accounting_app/core/money/exact_money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('exact money', () {
    test('parses zero, two, three and four exponent currencies', () {
      expect(Money.parse('101.5', 'JPY').minorUnits, 102);
      expect(Money.parse('101.5', 'GBP').minorUnits, 10150);
      expect(Money.parse('101.2345', 'KWD').minorUnits, 101234);
      expect(Money.parse('1.23456', 'CLF').minorUnits, 12346);
    });

    test('uses half-even rounding instead of binary floating point', () {
      expect(Money.parse('1.005', 'GBP').minorUnits, 100);
      expect(Money.parse('1.015', 'GBP').minorUnits, 102);
      expect(Money.parse('-1.005', 'GBP').minorUnits, -100);
      expect(Money.parse('-1.015', 'GBP').minorUnits, -102);
    });

    test('converts using an exact decimal rate and target exponent', () {
      final gbp = Money.parse('100.00', 'GBP');
      expect(
        gbp.convert(exactRate: '9.3000000000000001', targetCurrency: 'CNY'),
        Money.fromMinor(93000, 'CNY'),
      );
      expect(
        Money.fromMinor(
          1,
          'GBP',
        ).convert(exactRate: '1.5', targetCurrency: 'JPY'),
        Money.fromMinor(0, 'JPY'),
      );
      expect(
        Money.fromMinor(
          3,
          'GBP',
        ).convert(exactRate: '1', targetCurrency: 'JPY'),
        Money.fromMinor(0, 'JPY'),
      );
    });

    test('rejects invalid currencies, rates and mixed-currency arithmetic', () {
      expect(() => Money.parse('1', 'pounds'), throwsFormatException);
      expect(
        () => Money.parse(
          '1',
          'GBP',
        ).convert(exactRate: '0', targetCurrency: 'CNY'),
        throwsArgumentError,
      );
      expect(
        () => Money.parse('1', 'GBP') + Money.parse('1', 'CNY'),
        throwsArgumentError,
      );
    });
  });
}
