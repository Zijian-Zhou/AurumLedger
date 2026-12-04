import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/core/money/exact_money.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

/// A rate for converting 1 [from] into [to].
class FxQuote {
  const FxQuote({
    required this.from,
    required this.to,
    required this.rate,
    required this.effectiveDate,
    this.stale = false,
    this.manual = false,
  });

  final String from;
  final String to;

  /// Exact decimal string; never parsed into a double.
  final String rate;
  final String effectiveDate;

  /// The last known rate used because no fresh rate could be fetched.
  final bool stale;

  /// Typed by the user; never replaced by a fetched rate.
  final bool manual;

  int convert(int minor) => FxMath.convert(minor, from, to, rate);
}

/// Exact currency conversion on integer minor units (round half-even).
abstract final class FxMath {
  static int convert(int minor, String from, String to, String rate) {
    final decimal = ExactDecimal.parse(rate);
    if (decimal.coefficient <= BigInt.zero) {
      throw ArgumentError.value(rate, 'rate', 'must be positive');
    }
    final ten = BigInt.from(10);
    final numerator =
        BigInt.from(minor) *
        decimal.coefficient *
        ten.pow(CurrencyExponent.of(to));
    final denominator = ten.pow(decimal.scale + CurrencyExponent.of(from));
    return ExactDecimal.roundHalfEven(numerator, denominator).toInt();
  }

  /// Normalises a JSON number literal (possibly in e-notation) into a plain
  /// decimal string without going through binary floating point.
  static String plainDecimal(String literal) {
    final match = RegExp(r'^(\d+)(?:\.(\d+))?(?:[eE]([-+]?\d+))?$')
        .firstMatch(literal.trim());
    if (match == null) throw FormatException('Bad rate: $literal');
    var digits = '${match.group(1)}${match.group(2) ?? ''}';
    var point = match.group(1)!.length + int.parse(match.group(3) ?? '0');
    if (point <= 0) {
      digits = '${'0' * (1 - point)}$digits';
      point = 1;
    }
    if (point > digits.length) digits = digits.padRight(point, '0');
    final whole = digits.substring(0, point).replaceFirst(RegExp(r'^0+'), '');
    final fraction = digits.substring(point).replaceFirst(RegExp(r'0+$'), '');
    final head = whole.isEmpty ? '0' : whole;
    return fraction.isEmpty ? head : '$head.$fraction';
  }

  /// Reads `"CODE": <number>` from a provider response body as text.
  static String? rateIn(String body, String code) {
    final match = RegExp(
      '"$code"\\s*:\\s*([0-9]+(?:\\.[0-9]+)?(?:[eE][-+]?[0-9]+)?)',
    ).firstMatch(body);
    return match == null ? null : plainDecimal(match.group(1)!);
  }
}

/// Fetches rates (ECB reference rates via Frankfurter, with
/// open.er-api.com as fallback for currencies ECB does not publish), keeps
/// every retrieved rate in `fx_rate`, and falls back to the last known rate
/// when offline. Only currency codes and dates leave the device.
class FxService {
  FxService(
    this._db, {
    required this.client,
    required this.onChanged,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final FinancialDatabase _db;
  final http.Client client;
  final void Function() onChanged;
  final DateTime Function() _clock;
  static const _uuid = Uuid();
  static const _timeout = Duration(seconds: 8);

  final _latest = <String, (FxQuote, DateTime)>{};
  DateTime? _offlineUntil;
  bool _settling = false;

  /// Rate for converting [from] into [to] for an entry dated [date]: the
  /// day's reference rate for past dates, the live rate for today. Returns
  /// the last known rate marked [FxQuote.stale] when no fresh rate can be
  /// fetched, or null when this pair was never seen.
  Future<FxQuote?> quote(String from, String to, DateTime date) async {
    if (from == to) {
      return FxQuote(from: from, to: to, rate: '1', effectiveDate: '');
    }
    final now = _clock();
    final day = Dates.key(date);
    final historical = day.compareTo(Dates.key(now)) < 0;
    if (historical) {
      final stored = _db.storedFxRate(from, to, effectiveDate: day);
      if (stored != null) {
        return FxQuote(
          from: from,
          to: to,
          rate: stored.rate,
          effectiveDate: day,
        );
      }
    } else {
      final cached = _latest['$from/$to'];
      if (cached != null &&
          now.difference(cached.$2) < const Duration(minutes: 30)) {
        return cached.$1;
      }
    }
    final offline = _offlineUntil != null && now.isBefore(_offlineUntil!);
    if (!offline) {
      final fetched = await _fetch(from, to, historical ? day : null);
      if (fetched != null) {
        final effective = historical ? day : fetched.$2;
        _db.rememberFxRate(
          id: _uuid.v4(),
          from: from,
          to: to,
          rate: fetched.$1,
          effectiveDate: effective,
          provider: fetched.$3,
          retrievedAt: now,
        );
        final quote = FxQuote(
          from: from,
          to: to,
          rate: fetched.$1,
          effectiveDate: effective,
        );
        if (!historical) _latest['$from/$to'] = (quote, now);
        return quote;
      }
    }
    final last = _db.storedFxRate(from, to);
    if (last == null) return null;
    return FxQuote(
      from: from,
      to: to,
      rate: last.rate,
      effectiveDate: last.effectiveDate,
      stale: true,
    );
  }

  /// (rate, effective date, provider) or null when unreachable/unknown.
  Future<(String, String, String)?> _fetch(
    String from,
    String to,
    String? day,
  ) async {
    var reached = false;
    try {
      final response = await client
          .get(
            Uri.https(
              'api.frankfurter.dev',
              '/v1/${day ?? 'latest'}',
              <String, String>{'base': from, 'symbols': to},
            ),
          )
          .timeout(_timeout);
      reached = true;
      if (response.statusCode == 200) {
        final rate = FxMath.rateIn(response.body, to);
        final date = RegExp(r'"date"\s*:\s*"(\d{4}-\d{2}-\d{2})"')
            .firstMatch(response.body)
            ?.group(1);
        if (rate != null) {
          return (rate, date ?? day ?? Dates.key(_clock()), 'frankfurter');
        }
      }
    } on Object {
      // Fall through to the second provider.
    }
    try {
      final response = await client
          .get(Uri.https('open.er-api.com', '/v6/latest/$from'))
          .timeout(_timeout);
      reached = true;
      if (response.statusCode == 200) {
        final rate = FxMath.rateIn(response.body, to);
        if (rate != null) return (rate, Dates.key(_clock()), 'er-api');
      }
    } on Object {
      // Offline.
    }
    if (!reached) {
      // Avoid hammering the network while offline.
      _offlineUntil = _clock().add(const Duration(minutes: 1));
    }
    return null;
  }

  /// Gives every entry a base-currency amount and recomputes entries that
  /// were converted with a provisional (offline) rate once a fresh rate is
  /// available. Returns the number of entries changed.
  Future<int> settle() async {
    if (_settling) return 0;
    _settling = true;
    var changed = 0;
    try {
      for (final item in _db.fxWork()) {
        final date = Dates.parse(item.localDate);
        var amount = item.amountMinor;
        var rate = item.rate;
        var pending = false;
        final entered = item.enteredCurrency;
        if (entered != null && item.pending) {
          final fresh = await quote(entered, item.currency, date);
          if (fresh == null || fresh.stale) {
            pending = true;
          } else {
            amount = fresh.convert(item.enteredMinor!);
            rate = fresh.rate;
          }
        }
        int? base;
        if (item.currency == item.baseCurrency) {
          base = amount;
        } else if (entered == item.baseCurrency) {
          base = item.enteredMinor;
        } else {
          final toBase = await quote(item.currency, item.baseCurrency, date);
          if (toBase == null) {
            pending = true;
          } else {
            base = toBase.convert(amount);
            if (toBase.stale) pending = true;
          }
        }
        if (amount == item.amountMinor &&
            base == item.baseMinor &&
            pending == item.pending) {
          continue;
        }
        if (amount <= 0) continue;
        _db.revalueEvent(
          item.eventId,
          amountMinor: amount,
          baseMinor: base,
          rate: rate,
          pending: pending,
          now: _clock(),
        );
        changed++;
      }
    } finally {
      _settling = false;
    }
    if (changed > 0) onChanged();
    return changed;
  }
}
