import 'package:accounting_app/core/money/exact_money.dart';

/// Exact, allocation-light money formatting from integer minor units. Digits
/// are produced from the integer itself, never through a double.
abstract final class MoneyFormat {
  static const _symbols = <String, String>{
    'GBP': '£',
    'USD': r'$',
    'EUR': '€',
    'CNY': '¥',
    'JPY': '¥',
    'HKD': r'HK$',
    'TWD': r'NT$',
    'SGD': r'S$',
    'AUD': r'A$',
    'CAD': r'C$',
    'KRW': '₩',
    'INR': '₹',
    'CHF': 'CHF ',
    'MOP': 'MOP ',
    'NZD': r'NZ$',
    'THB': '฿',
    'PHP': '₱',
    'VND': '₫',
    'RUB': '₽',
    'TRY': '₺',
    'BRL': r'R$',
    'MXN': r'MX$',
    'ILS': '₪',
  };

  /// (English, Chinese) names of the currencies offered in pickers.
  static const _names = <String, (String, String)>{
    'CNY': ('Chinese yuan', '人民币'),
    'GBP': ('British pound', '英镑'),
    'USD': ('US dollar', '美元'),
    'EUR': ('Euro', '欧元'),
    'HKD': ('Hong Kong dollar', '港币'),
    'JPY': ('Japanese yen', '日元'),
    'SGD': ('Singapore dollar', '新加坡元'),
    'AUD': ('Australian dollar', '澳元'),
    'CAD': ('Canadian dollar', '加元'),
    'KRW': ('South Korean won', '韩元'),
    'TWD': ('New Taiwan dollar', '新台币'),
    'MOP': ('Macanese pataca', '澳门元'),
    'NZD': ('New Zealand dollar', '新西兰元'),
    'CHF': ('Swiss franc', '瑞士法郎'),
    'INR': ('Indian rupee', '印度卢比'),
    'THB': ('Thai baht', '泰铢'),
    'MYR': ('Malaysian ringgit', '马来西亚林吉特'),
    'IDR': ('Indonesian rupiah', '印尼盾'),
    'PHP': ('Philippine peso', '菲律宾比索'),
    'VND': ('Vietnamese dong', '越南盾'),
    'AED': ('UAE dirham', '阿联酋迪拉姆'),
    'SEK': ('Swedish krona', '瑞典克朗'),
    'NOK': ('Norwegian krone', '挪威克朗'),
    'DKK': ('Danish krone', '丹麦克朗'),
    'PLN': ('Polish złoty', '波兰兹罗提'),
    'CZK': ('Czech koruna', '捷克克朗'),
    'HUF': ('Hungarian forint', '匈牙利福林'),
    'RUB': ('Russian ruble', '俄罗斯卢布'),
    'TRY': ('Turkish lira', '土耳其里拉'),
    'ILS': ('Israeli shekel', '以色列新谢克尔'),
    'ZAR': ('South African rand', '南非兰特'),
    'BRL': ('Brazilian real', '巴西雷亚尔'),
    'MXN': ('Mexican peso', '墨西哥比索'),
  };

  /// Every currency offered in the searchable picker, common ones first.
  static final List<String> all = <String>{
    ...common,
    ..._names.keys,
  }.toList(growable: false);

  static String? name(String currency, {required bool chinese}) {
    final names = _names[currency];
    return names == null ? null : (chinese ? names.$2 : names.$1);
  }

  /// Currencies offered first in pickers.
  static const common = <String>[
    'CNY',
    'GBP',
    'USD',
    'EUR',
    'HKD',
    'JPY',
    'SGD',
    'AUD',
    'CAD',
    'KRW',
  ];

  static String symbol(String currency) => _symbols[currency] ?? '$currency ';

  /// `£1,234.50`, `−£3.20`, or with [signed] `+£12.00`.
  static String format(
    int minor,
    String currency, {
    bool signed = false,
    bool symbol = true,
  }) {
    final sign = minor < 0 ? '−' : (signed && minor > 0 ? '+' : '');
    return '$sign${symbol ? MoneyFormat.symbol(currency) : ''}${_grouped(minor.abs(), currency)}';
  }

  /// Short form for dense cells: `1.2k`, `35k`, `3.4M`, or `1.2万` in Chinese.
  static String compact(int minor, String currency, {bool chinese = false}) {
    final exponent = CurrencyExponent.of(currency);
    final unit = BigInt.from(10).pow(exponent);
    final absMinor = BigInt.from(minor.abs());
    final major = absMinor ~/ unit;
    final sign = minor < 0 ? '−' : '';
    String scaled(BigInt divisor, String suffix) {
      // One decimal, rounded half-even, trailing .0 dropped.
      final tenths = ExactDecimal.roundHalfEven(
        absMinor * BigInt.from(10),
        divisor * unit,
      );
      final whole = tenths ~/ BigInt.from(10);
      final fraction = tenths.remainder(BigInt.from(10));
      final body = whole >= BigInt.from(100) || fraction == BigInt.zero
          ? '$whole'
          : '$whole.$fraction';
      return '$sign$body$suffix';
    }

    if (chinese) {
      if (major >= BigInt.from(100000000)) {
        return scaled(BigInt.from(100000000), '亿');
      }
      if (major >= BigInt.from(10000)) return scaled(BigInt.from(10000), '万');
    } else {
      if (major >= BigInt.from(1000000)) {
        return scaled(BigInt.from(1000000), 'M');
      }
      if (major >= BigInt.from(1000)) return scaled(BigInt.from(1000), 'k');
    }
    final rounded = ExactDecimal.roundHalfEven(absMinor, unit);
    return '$sign$rounded';
  }

  /// Editable plain decimal, e.g. `1234.5` (no grouping, no symbol).
  static String plain(int minor, String currency) {
    final exponent = CurrencyExponent.of(currency);
    final digits = minor.abs().toString().padLeft(exponent + 1, '0');
    final sign = minor < 0 ? '-' : '';
    if (exponent == 0) return '$sign$digits';
    return '$sign${digits.substring(0, digits.length - exponent)}.${digits.substring(digits.length - exponent)}';
  }

  static String _grouped(int absMinor, String currency) {
    final exponent = CurrencyExponent.of(currency);
    final digits = absMinor.toString().padLeft(exponent + 1, '0');
    final whole = digits.substring(0, digits.length - exponent);
    final buffer = StringBuffer();
    for (var index = 0; index < whole.length; index++) {
      if (index > 0 && (whole.length - index) % 3 == 0) buffer.write(',');
      buffer.write(whole[index]);
    }
    if (exponent > 0) {
      buffer
        ..write('.')
        ..write(digits.substring(digits.length - exponent));
    }
    return buffer.toString();
  }
}
