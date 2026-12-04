class CurrencyExponent {
  const CurrencyExponent._();

  static const Set<String> _zeroDecimal = <String>{
    'BIF',
    'CLP',
    'DJF',
    'GNF',
    'ISK',
    'JPY',
    'KMF',
    'KRW',
    'PYG',
    'RWF',
    'UGX',
    'UYI',
    'VND',
    'VUV',
    'XAF',
    'XOF',
    'XPF',
  };

  static const Set<String> _threeDecimal = <String>{
    'BHD',
    'IQD',
    'JOD',
    'KWD',
    'LYD',
    'OMR',
    'TND',
  };

  static const Set<String> _fourDecimal = <String>{'CLF', 'UYW'};

  static int of(String currency) {
    final code = normalizeCurrency(currency);
    if (_zeroDecimal.contains(code)) return 0;
    if (_threeDecimal.contains(code)) return 3;
    if (_fourDecimal.contains(code)) return 4;
    return 2;
  }

  static String normalizeCurrency(String currency) {
    final code = currency.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
      throw FormatException(
        'Currency must be a three-letter ISO code: $currency',
      );
    }
    return code;
  }
}

class ExactDecimal {
  const ExactDecimal._(this.coefficient, this.scale);

  final BigInt coefficient;
  final int scale;

  factory ExactDecimal.parse(String source) {
    final value = source.trim();
    final match = RegExp(r'^([+-]?)(\d+)(?:\.(\d+))?$').firstMatch(value);
    if (match == null) throw FormatException('Invalid exact decimal: $source');
    final fraction = match.group(3) ?? '';
    final digits = '${match.group(2)}$fraction';
    final sign = match.group(1) == '-' ? BigInt.from(-1) : BigInt.one;
    return ExactDecimal._(BigInt.parse(digits) * sign, fraction.length);
  }

  BigInt toScaledInteger(int targetScale) {
    if (targetScale < 0) throw ArgumentError.value(targetScale, 'targetScale');
    if (scale <= targetScale) {
      return coefficient * _pow10(targetScale - scale);
    }
    return roundHalfEven(coefficient, _pow10(scale - targetScale));
  }

  @override
  String toString() {
    final negative = coefficient.isNegative;
    final digits = coefficient.abs().toString().padLeft(scale + 1, '0');
    final value = scale == 0
        ? digits
        : '${digits.substring(0, digits.length - scale)}.${digits.substring(digits.length - scale)}';
    return negative ? '-$value' : value;
  }

  static BigInt roundHalfEven(BigInt numerator, BigInt denominator) {
    if (denominator <= BigInt.zero) {
      throw ArgumentError.value(denominator, 'denominator', 'must be positive');
    }
    final negative = numerator.isNegative;
    final absolute = numerator.abs();
    final quotient = absolute ~/ denominator;
    final remainder = absolute.remainder(denominator);
    final doubled = remainder * BigInt.from(2);
    final increment =
        doubled > denominator || (doubled == denominator && quotient.isOdd);
    final rounded = increment ? quotient + BigInt.one : quotient;
    return negative ? -rounded : rounded;
  }

  static BigInt _pow10(int exponent) => BigInt.from(10).pow(exponent);
}

class Money {
  const Money._(this.minorUnits, this.currency);

  static final BigInt _minSqliteInteger = BigInt.parse('-9223372036854775808');
  static final BigInt _maxSqliteInteger = BigInt.parse('9223372036854775807');

  final int minorUnits;
  final String currency;

  factory Money.fromMinor(int minorUnits, String currency) {
    final amount = BigInt.from(minorUnits);
    _checkSqliteRange(amount);
    return Money._(minorUnits, CurrencyExponent.normalizeCurrency(currency));
  }

  factory Money.parse(String majorUnits, String currency) {
    final code = CurrencyExponent.normalizeCurrency(currency);
    final minor = ExactDecimal.parse(majorUnits)
        .toScaledInteger(CurrencyExponent.of(code));
    _checkSqliteRange(minor);
    return Money._(minor.toInt(), code);
  }

  Money convert({required String exactRate, required String targetCurrency}) {
    final target = CurrencyExponent.normalizeCurrency(targetCurrency);
    final rate = ExactDecimal.parse(exactRate);
    if (rate.coefficient <= BigInt.zero) {
      throw ArgumentError.value(exactRate, 'exactRate', 'must be positive');
    }
    final numerator =
        BigInt.from(minorUnits) *
        rate.coefficient *
        BigInt.from(10).pow(CurrencyExponent.of(target));
    final denominator = BigInt.from(10)
        .pow(CurrencyExponent.of(currency) + rate.scale);
    final converted = ExactDecimal.roundHalfEven(numerator, denominator);
    _checkSqliteRange(converted);
    return Money._(converted.toInt(), target);
  }

  Money operator +(Money other) {
    _requireSameCurrency(other);
    final result = BigInt.from(minorUnits) + BigInt.from(other.minorUnits);
    _checkSqliteRange(result);
    return Money._(result.toInt(), currency);
  }

  Money operator -(Money other) {
    _requireSameCurrency(other);
    final result = BigInt.from(minorUnits) - BigInt.from(other.minorUnits);
    _checkSqliteRange(result);
    return Money._(result.toInt(), currency);
  }

  void _requireSameCurrency(Money other) {
    if (currency != other.currency) {
      throw ArgumentError('Cannot combine $currency and ${other.currency}');
    }
  }

  static void _checkSqliteRange(BigInt value) {
    if (value < _minSqliteInteger || value > _maxSqliteInteger) {
      throw RangeError('Money amount exceeds signed SQLite INTEGER range');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.minorUnits == minorUnits &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(minorUnits, currency);

  @override
  String toString() => '$currency $minorUnits minor units';
}
