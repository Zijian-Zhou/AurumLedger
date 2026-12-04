import 'package:accounting_app/core/fx/fx_rate_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fallback is cached exactly and marked stale when offline', () async {
    final date = DateTime.utc(2026, 10, 16);
    final fallback = _StubRepository(
      FxRateQuote(
        base: 'GBP',
        quote: 'CNY',
        exactRate: '9.3000000000000001',
        effectiveAt: date,
        provider: 'fixture-fallback',
        isStale: false,
      ),
    );
    final repository = ResilientFxRateRepository(
      primary: _FailingRepository(),
      fallback: fallback,
    );

    final first = await repository.quote(
      base: 'GBP',
      quote: 'CNY',
      effectiveAt: date,
    );
    expect(first.exactRate, '9.3000000000000001');
    expect(first.isStale, isFalse);

    fallback.fail = true;
    final cached = await repository.quote(
      base: 'GBP',
      quote: 'CNY',
      effectiveAt: date,
    );
    expect(cached.exactRate, first.exactRate);
    expect(cached.isStale, isTrue);
  });
}

class _StubRepository implements FxRateRepository {
  _StubRepository(this.value);

  final FxRateQuote value;
  bool fail = false;

  @override
  Future<FxRateQuote> quote({
    required String base,
    required String quote,
    required DateTime effectiveAt,
  }) async {
    if (fail) throw StateError('offline');
    return value;
  }
}

class _FailingRepository implements FxRateRepository {
  @override
  Future<FxRateQuote> quote({
    required String base,
    required String quote,
    required DateTime effectiveAt,
  }) {
    throw StateError('primary unavailable');
  }
}
