class FxRateQuote {
  const FxRateQuote({
    required this.base,
    required this.quote,
    required this.exactRate,
    required this.effectiveAt,
    required this.provider,
    required this.isStale,
  });

  final String base;
  final String quote;
  final String exactRate;
  final DateTime effectiveAt;
  final String provider;
  final bool isStale;

  FxRateQuote asStale() => FxRateQuote(
    base: base,
    quote: quote,
    exactRate: exactRate,
    effectiveAt: effectiveAt,
    provider: provider,
    isStale: true,
  );
}

abstract interface class FxRateRepository {
  Future<FxRateQuote> quote({
    required String base,
    required String quote,
    required DateTime effectiveAt,
  });
}

class ResilientFxRateRepository implements FxRateRepository {
  ResilientFxRateRepository({required this.primary, required this.fallback});

  final FxRateRepository primary;
  final FxRateRepository fallback;
  final Map<String, FxRateQuote> _cache = <String, FxRateQuote>{};

  @override
  Future<FxRateQuote> quote({
    required String base,
    required String quote,
    required DateTime effectiveAt,
  }) async {
    final key = _key(base, quote, effectiveAt);
    try {
      final result = await primary.quote(
        base: base,
        quote: quote,
        effectiveAt: effectiveAt,
      );
      _cache[key] = result;
      return result;
    } catch (_) {
      try {
        final result = await fallback.quote(
          base: base,
          quote: quote,
          effectiveAt: effectiveAt,
        );
        _cache[key] = result;
        return result;
      } catch (_) {
        final cached = _cache[key];
        if (cached != null) return cached.asStale();
        rethrow;
      }
    }
  }

  static String _key(String base, String quote, DateTime date) =>
      '$base/$quote/${date.toUtc().toIso8601String().substring(0, 10)}';
}
