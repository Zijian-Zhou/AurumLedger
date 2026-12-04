import 'package:accounting_app/core/money/exact_money.dart';

/// Calculator state for the entry keypad. Operands are decimal literals with
/// at most the currency's minor-unit precision; evaluation uses exact
/// rationals with normal precedence and rounds half-even only once, to minor
/// units, at the end. No binary floating point is involved.
class AmountExpression {
  const AmountExpression._(this.tokens, this.currency);

  factory AmountExpression.empty(String currency) =>
      AmountExpression._(const <String>[], currency);

  /// Starts from an existing amount, e.g. when editing an entry.
  factory AmountExpression.fromMinor(int minor, String currency) {
    if (minor == 0) return AmountExpression.empty(currency);
    return AmountExpression._(<String>[_plainMajor(minor, currency)], currency);
  }

  static const operators = <String>{'+', '−', '×', '÷'};
  static const maxIntegerDigits = 12;

  final List<String> tokens;
  final String currency;

  int get _exponent => CurrencyExponent.of(currency);
  bool get isEmpty => tokens.isEmpty;
  bool get hasOperator => tokens.any(operators.contains);

  String get display => tokens.isEmpty ? '0' : tokens.join(' ');

  AmountExpression input(String key) {
    final next = List<String>.of(tokens);
    final last = next.isEmpty ? null : next.last;
    final lastIsOperator = last != null && operators.contains(last);
    if (operators.contains(key)) {
      if (last == null) return this;
      if (lastIsOperator) {
        next[next.length - 1] = key;
      } else {
        next.add(key);
      }
      return AmountExpression._(next, currency);
    }
    if (key == '.') {
      if (_exponent == 0) return this;
      if (last == null || lastIsOperator) {
        next.add('0.');
      } else if (!last.contains('.')) {
        next[next.length - 1] = '$last.';
      } else {
        return this;
      }
      return AmountExpression._(next, currency);
    }
    if (!RegExp(r'^\d$').hasMatch(key)) {
      throw ArgumentError.value(key, 'key');
    }
    if (last == null || lastIsOperator) {
      next.add(key);
      return AmountExpression._(next, currency);
    }
    final parts = last.split('.');
    if (parts.length == 2) {
      if (parts[1].length >= _exponent) return this;
    } else {
      if (last == '0') {
        next[next.length - 1] = key;
        return AmountExpression._(next, currency);
      }
      if (parts[0].length >= maxIntegerDigits) return this;
    }
    next[next.length - 1] = '$last$key';
    return AmountExpression._(next, currency);
  }

  AmountExpression backspace() {
    if (tokens.isEmpty) return this;
    final next = List<String>.of(tokens);
    final last = next.removeLast();
    if (!operators.contains(last) && last.length > 1) {
      final trimmed = last.substring(0, last.length - 1);
      if (trimmed != '0' || last.length > 2) next.add(trimmed);
    }
    return AmountExpression._(next, currency);
  }

  /// Exact result in minor units, or null for an incomplete or invalid
  /// expression (e.g. division by zero).
  int? evaluateMinor() {
    final terms = List<String>.of(tokens);
    if (terms.isNotEmpty && operators.contains(terms.last)) {
      terms.removeLast();
    }
    if (terms.isEmpty) return 0;
    // First pass: × and ÷ ; second pass: + and −.
    final values = <_Rational>[_Rational.parse(terms.first)];
    final pending = <String>[];
    for (var index = 1; index < terms.length; index += 2) {
      final operator = terms[index];
      final operand = _Rational.parse(terms[index + 1]);
      if (operator == '×' || operator == '÷') {
        final left = values.removeLast();
        if (operator == '÷' && operand.isZero) return null;
        values.add(operator == '×' ? left * operand : left / operand);
      } else {
        pending.add(operator);
        values.add(operand);
      }
    }
    var result = values.first;
    for (var index = 0; index < pending.length; index++) {
      result = pending[index] == '+'
          ? result + values[index + 1]
          : result - values[index + 1];
    }
    final scaled = result.numerator * BigInt.from(10).pow(_exponent);
    final minor = ExactDecimal.roundHalfEven(scaled, result.denominator);
    if (minor.bitLength > 62) return null;
    return minor.toInt();
  }

  static String _plainMajor(int minor, String currency) {
    final exponent = CurrencyExponent.of(currency);
    final digits = minor.abs().toString().padLeft(exponent + 1, '0');
    if (exponent == 0) return digits;
    final whole = digits.substring(0, digits.length - exponent);
    var fraction = digits.substring(digits.length - exponent);
    fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty ? whole : '$whole.$fraction';
  }
}

class _Rational {
  _Rational(BigInt numerator, BigInt denominator)
    : numerator = denominator.isNegative ? -numerator : numerator,
      denominator = denominator.abs();

  factory _Rational.parse(String literal) {
    final value = literal.endsWith('.')
        ? literal.substring(0, literal.length - 1)
        : literal;
    final decimal = ExactDecimal.parse(value.isEmpty ? '0' : value);
    return _Rational(decimal.coefficient, BigInt.from(10).pow(decimal.scale));
  }

  final BigInt numerator;
  final BigInt denominator;

  bool get isZero => numerator == BigInt.zero;

  _Rational operator +(_Rational other) => _Rational(
    numerator * other.denominator + other.numerator * denominator,
    denominator * other.denominator,
  );

  _Rational operator -(_Rational other) => _Rational(
    numerator * other.denominator - other.numerator * denominator,
    denominator * other.denominator,
  );

  _Rational operator *(_Rational other) =>
      _Rational(numerator * other.numerator, denominator * other.denominator);

  _Rational operator /(_Rational other) =>
      _Rational(numerator * other.denominator, denominator * other.numerator);
}
