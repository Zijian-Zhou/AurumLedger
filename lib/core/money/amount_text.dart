import 'package:accounting_app/core/money/exact_money.dart';

/// Parses human-written amounts from imported tables into exact signed minor
/// units, without ever going through a binary double.
///
/// Accepts currency symbols/codes, spaces, `,` `'` thousands grouping,
/// decimal comma (`1.234,56`), leading/trailing `-` or `−`, `+`, and
/// accounting parentheses `(12.30)`. Fractional digits beyond the currency's
/// precision are an error unless they are zeros: values are never rounded
/// silently.
abstract final class AmountText {
  static int? parseMinor(String raw, String currency) {
    var text = raw.trim();
    if (text.isEmpty) return null;
    var negative = false;
    if (text.startsWith('(') && text.endsWith(')')) {
      negative = true;
      text = text.substring(1, text.length - 1).trim();
    }
    text = text.replaceAll('−', '-');
    // Strip everything except digits, separators and signs (symbols, codes).
    text = text.replaceAll(RegExp(r"[^0-9.,'\-+  ]"), '').trim();
    if (text.startsWith('-')) {
      negative = !negative;
      text = text.substring(1).trim();
    } else if (text.startsWith('+')) {
      text = text.substring(1).trim();
    }
    if (text.endsWith('-')) {
      negative = !negative;
      text = text.substring(0, text.length - 1).trim();
    }
    text = text.replaceAll(RegExp(r"[ ' ]"), '');
    if (text.isEmpty || text.contains('-') || text.contains('+')) return null;

    final lastDot = text.lastIndexOf('.');
    final lastComma = text.lastIndexOf(',');
    String whole;
    String fraction;
    if (lastDot >= 0 && lastComma >= 0) {
      final decimal = lastDot > lastComma ? '.' : ',';
      final group = decimal == '.' ? ',' : '.';
      final at = text.lastIndexOf(decimal);
      whole = text.substring(0, at).replaceAll(group, '');
      fraction = text.substring(at + 1);
    } else if (lastComma >= 0) {
      final parts = text.split(',');
      // `1,234` / `12,345,678` are grouping; `12,5` / `0,99` are decimals.
      final grouping =
          parts.length > 2 ||
          (parts.last.length == 3 &&
              parts.first.isNotEmpty &&
              parts.first != '0');
      if (grouping) {
        if (parts.skip(1).any((part) => part.length != 3)) return null;
        whole = parts.join();
        fraction = '';
      } else {
        whole = parts.first;
        fraction = parts.last;
      }
    } else if (lastDot >= 0) {
      final parts = text.split('.');
      if (parts.length > 2) {
        // `1.234.567` grouping.
        if (parts.skip(1).any((part) => part.length != 3)) return null;
        whole = parts.join();
        fraction = '';
      } else {
        whole = parts.first;
        fraction = parts.last;
      }
    } else {
      whole = text;
      fraction = '';
    }
    if (whole.isEmpty) whole = '0';
    if (!RegExp(r'^\d+$').hasMatch(whole) ||
        (fraction.isNotEmpty && !RegExp(r'^\d+$').hasMatch(fraction))) {
      return null;
    }
    final exponent = CurrencyExponent.of(currency);
    if (fraction.length > exponent) {
      if (fraction.substring(exponent).replaceAll('0', '').isNotEmpty) {
        return null;
      }
      fraction = fraction.substring(0, exponent);
    }
    final digits = '$whole${fraction.padRight(exponent, '0')}';
    if (digits.replaceFirst(RegExp('^0+'), '').length > 15) return null;
    final minor = int.parse(digits);
    return negative ? -minor : minor;
  }
}
