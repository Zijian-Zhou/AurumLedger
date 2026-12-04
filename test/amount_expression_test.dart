import 'package:accounting_app/core/money/amount_expression.dart';
import 'package:accounting_app/shared/money_format.dart';
import 'package:flutter_test/flutter_test.dart';

AmountExpression type(String keys, {String currency = 'GBP'}) {
  var expression = AmountExpression.empty(currency);
  for (final key in keys.split(' ')) {
    expression = key == '<' ? expression.backspace() : expression.input(key);
  }
  return expression;
}

void main() {
  group('AmountExpression', () {
    test('digits respect currency precision', () {
      expect(type('1 2 . 3 4 5').evaluateMinor(), 1234);
      expect(type('1 2 . 3 4 5', currency: 'JPY').evaluateMinor(), 12345);
      expect(type('1 . 2 3 4 5', currency: 'KWD').evaluateMinor(), 1234);
      expect(type('0 0 7').display, '7');
    });

    test('exact arithmetic with precedence and no float drift', () {
      expect(type('0 . 1 + 0 . 2').evaluateMinor(), 30);
      expect(type('1 0 + 2 × 3').evaluateMinor(), 1600);
      expect(type('1 0 0 ÷ 3').evaluateMinor(), 3333);
      expect(type('2 0 − 5 . 5 0').evaluateMinor(), 1450);
      // Half-even at the final rounding only: 0.125 -> 0.12, 0.135 -> 0.14.
      expect(type('0 . 2 5 ÷ 2').evaluateMinor(), 12);
      expect(type('0 . 2 7 ÷ 2').evaluateMinor(), 14);
    });

    test('trailing operator is ignored, division by zero is invalid', () {
      expect(type('1 2 +').evaluateMinor(), 1200);
      expect(type('5 ÷ 0').evaluateMinor(), isNull);
    });

    test('operators replace each other and backspace edits tokens', () {
      expect(type('5 + ×').display, '5 ×');
      expect(type('1 2 . 5 <').display, '12.');
      expect(type('1 2 + <').display, '12');
      expect(type('+').isEmpty, isTrue);
    });

    test('round trips existing amounts for editing', () {
      expect(AmountExpression.fromMinor(1250, 'GBP').display, '12.5');
      expect(AmountExpression.fromMinor(1200, 'GBP').display, '12');
      expect(AmountExpression.fromMinor(1250, 'GBP').evaluateMinor(), 1250);
      expect(AmountExpression.fromMinor(500, 'JPY').display, '500');
    });
  });

  group('MoneyFormat', () {
    test('formats exactly from minor units', () {
      expect(MoneyFormat.format(123456789, 'GBP'), '£1,234,567.89');
      expect(MoneyFormat.format(-320, 'CNY'), '−¥3.20');
      expect(MoneyFormat.format(1200, 'GBP', signed: true), '+£12.00');
      expect(MoneyFormat.format(5, 'JPY'), '¥5');
      expect(MoneyFormat.format(1, 'KWD'), 'KWD 0.001');
      // Beyond double precision: still exact.
      expect(
        MoneyFormat.format(9007199254740993, 'USD'),
        r'$90,071,992,547,409.93',
      );
    });

    test('compact form for dense cells', () {
      expect(MoneyFormat.compact(123456, 'GBP'), '1.2k');
      expect(MoneyFormat.compact(4500000, 'GBP'), '45k');
      expect(MoneyFormat.compact(99950, 'GBP'), '1000'); // 999.50 half-even
      expect(MoneyFormat.compact(2500000, 'CNY', chinese: true), '2.5万');
      expect(MoneyFormat.compact(-800, 'GBP'), '−8');
    });

    test('plain is re-parseable', () {
      expect(MoneyFormat.plain(-1205, 'GBP'), '-12.05');
      expect(MoneyFormat.plain(7, 'JPY'), '7');
    });
  });
}
