import 'dart:async';

import 'package:accounting_app/data/fx/fx_service.dart';
import 'package:http/http.dart' as http;
import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/data/book_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The open database; overridden in `main` (or tests) with a real instance.
final databaseProvider = Provider<FinancialDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

/// Incremented after every committed change so read models recompute.
final revisionProvider = NotifierProvider<RevisionNotifier, int>(
  RevisionNotifier.new,
);

class RevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final storeProvider = Provider<BookStore>((ref) {
  final database = ref.watch(databaseProvider);
  return BookStore(
    database,
    onChanged: () => ref.read(revisionProvider.notifier).bump(),
  );
});

/// Read access to the database that invalidates on every change. Widgets that
/// `watch` this rebuild after any mutation.
/// HTTP client for exchange rates only (the app's single network use).
final fxClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final fxServiceProvider = Provider<FxService>(
  (ref) => FxService(
    ref.watch(databaseProvider),
    client: ref.watch(fxClientProvider),
    onChanged: () => ref.read(revisionProvider.notifier).bump(),
  ),
);

final booksProvider = NotifierProvider<BooksNotifier, FinancialDatabase>(
  BooksNotifier.new,
);

class BooksNotifier extends Notifier<FinancialDatabase> {
  @override
  FinancialDatabase build() {
    ref.watch(revisionProvider);
    return ref.watch(databaseProvider);
  }

  /// The database object is the same after every change, so equality would
  /// suppress updates; any rebuild here means the data changed.
  @override
  bool updateShouldNotify(FinancialDatabase previous, FinancialDatabase next) =>
      true;
}

final ledgersProvider = Provider<List<LedgerView>>(
  (ref) => ref.watch(booksProvider).listLedgers(),
);

/// The ledger currently in view, or null before onboarding.
final currentLedgerProvider = Provider<LedgerView?>((ref) {
  final ledgers = ref.watch(ledgersProvider);
  final selected = ref.watch(settingsProvider.select((s) => s.ledgerId));
  return ledgers.where((l) => l.id == selected).firstOrNull ??
      ledgers.firstOrNull;
});

final accountsProvider = Provider<List<AccountView>>((ref) {
  final ledger = ref.watch(currentLedgerProvider);
  if (ledger == null) return const <AccountView>[];
  return ref.watch(booksProvider).listAccounts(ledger.id);
});

/// Accounts of every ledger, for cross-ledger transfers.
final allAccountsProvider = Provider<List<AccountView>>((ref) {
  final books = ref.watch(booksProvider);
  return <AccountView>[
    for (final ledger in ref.watch(ledgersProvider))
      ...books.listAccounts(ledger.id),
  ];
});

final categoriesProvider = Provider.family<List<CategoryView>, EventKind>((
  ref,
  kind,
) {
  final ledger = ref.watch(currentLedgerProvider);
  if (ledger == null) return const <CategoryView>[];
  return ref.watch(booksProvider).listCategories(ledger.id, kind);
});

// --- Settings ----------------------------------------------------------------

enum AppThemeMode { system, light, dark, amoled }

@immutable
class AppSettings {
  const AppSettings({
    this.theme = AppThemeMode.dark,
    this.locale,
    this.ledgerId,
    this.hideAmounts = false,
    this.homeByCurrency = false,
  });

  final AppThemeMode theme;

  /// Null follows the system language.
  final Locale? locale;
  final String? ledgerId;
  final bool hideAmounts;

  /// Home card shows income/expense per typed currency (multi-currency).
  final bool homeByCurrency;

  AppSettings copyWith({
    AppThemeMode? theme,
    Locale? Function()? locale,
    String? Function()? ledgerId,
    bool? hideAmounts,
    bool? homeByCurrency,
  }) => AppSettings(
    theme: theme ?? this.theme,
    locale: locale == null ? this.locale : locale(),
    ledgerId: ledgerId == null ? this.ledgerId : ledgerId(),
    hideAmounts: hideAmounts ?? this.hideAmounts,
    homeByCurrency: homeByCurrency ?? this.homeByCurrency,
  );
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

class SettingsNotifier extends Notifier<AppSettings> {
  static const _theme = 'theme';
  static const _locale = 'locale';
  static const _ledger = 'ledger';
  static const _hide = 'hide_amounts';
  static const _byCurrency = 'home_by_currency';

  FinancialDatabase get _db => ref.read(databaseProvider);

  @override
  AppSettings build() {
    final prefs = ref.watch(databaseProvider).readPreferences();
    final locale = prefs[_locale];
    return AppSettings(
      theme: AppThemeMode.values.firstWhere(
        (mode) => mode.name == prefs[_theme],
        orElse: () => AppThemeMode.dark,
      ),
      locale: locale == null ? null : Locale(locale),
      ledgerId: prefs[_ledger],
      hideAmounts: prefs[_hide] == 'true',
      homeByCurrency: prefs[_byCurrency] == 'true',
    );
  }

  void _write(String key, String? value) =>
      _db.writePreference(key, value, now: DateTime.now());

  void setTheme(AppThemeMode theme) {
    _write(_theme, theme.name);
    state = state.copyWith(theme: theme);
  }

  void setLocale(Locale? locale) {
    _write(_locale, locale?.languageCode);
    state = state.copyWith(locale: () => locale);
  }

  void selectLedger(String id) {
    _write(_ledger, id);
    state = state.copyWith(ledgerId: () => id);
  }

  void setHideAmounts(bool hide) {
    _write(_hide, hide.toString());
    state = state.copyWith(hideAmounts: hide);
  }

  void setHomeByCurrency(bool value) {
    _write(_byCurrency, value.toString());
    state = state.copyWith(homeByCurrency: value);
  }
}

// --- Approximate totals ------------------------------------------------------

/// Key for [approxTotalProvider]: the target currency and the balances to
/// convert, e.g. `GBP|CNY=298000,USD=-100`.
String approxTotalKey(String target, Map<String, int> balances) {
  final parts = <String>[
    for (final entry in balances.entries)
      if (entry.value != 0) '${entry.key}=${entry.value}',
  ]..sort();
  return '$target|${parts.join(',')}';
}

/// Sum of the balances in a key converted to its target currency at the
/// latest known rates (fetched when online); null while a rate is unknown.
final approxTotalProvider = FutureProvider.autoDispose.family<int?, String>((
  ref,
  key,
) async {
  final split = key.indexOf('|');
  final target = key.substring(0, split);
  final fx = ref.read(fxServiceProvider);
  // Recomputed when the books change (a newly stored rate included).
  ref.watch(revisionProvider);
  final today = DateTime.now();
  var total = 0;
  for (final part in key.substring(split + 1).split(',')) {
    if (part.isEmpty) continue;
    final [code, value] = part.split('=');
    final minor = int.parse(value);
    if (code == target) {
      total += minor;
      continue;
    }
    final quote = await fx.quote(code, target, today);
    if (quote == null) {
      // No rate yet (offline, or the network not ready at start-up): try
      // again shortly rather than keeping the gap while the page is open.
      final retry = Timer(const Duration(seconds: 70), ref.invalidateSelf);
      ref.onDispose(retry.cancel);
      return null;
    }
    // Convert the magnitude so rounding is symmetric for negative balances.
    final converted = quote.convert(minor.abs());
    total += minor < 0 ? -converted : converted;
  }
  return total;
});
