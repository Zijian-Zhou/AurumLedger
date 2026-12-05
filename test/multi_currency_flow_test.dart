import 'package:accounting_app/app/app.dart';
import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/data/book_store.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late FinancialDatabase db;

  setUp(() => db = FinancialDatabase.fromConnection(sqlite3.openInMemory()));
  tearDown(() => db.close());

  final rates = MockClient((request) async {
    final to = request.url.queryParameters['symbols'];
    return http.Response(
      '{"base":"USD","date":"2026-12-04","rates":{"$to":0.75}}',
      200,
    );
  });

  Future<void> keys(WidgetTester tester, String sequence) async {
    for (final key in sequence.split(' ')) {
      await tester.tap(find.byKey(Key('key-$key')));
      await tester.pump();
    }
  }

  testWidgets('record in a secondary currency with a subcategory', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          fxClientProvider.overrideWithValue(rates),
        ],
        child: const AurumApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('welcome-locale-en')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('currency-GBP')));
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const Key('extra-currency-USD'))),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('extra-currency-USD')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();
    expect(db.listLedgers().single.extraCurrencies, <String>['USD']);

    // Add a subcategory from the entry screen's category manager.
    await tester.tap(find.byKey(const Key('quick-entry-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-manage')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-subcategory-Dining')));
    await tester.pumpAndSettle();
    expect(find.text('Subcategory of Dining'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('category-name')), 'Lunch');
    await tester.tap(find.byKey(const Key('category-save')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Picking the parent offers its subcategories.
    await tester.tap(find.byKey(const Key('category-Dining')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('subcategory-Lunch')));
    await tester.pumpAndSettle();
    expect(find.text('Dining · Lunch'), findsOneWidget);

    // Type 10 USD: converted live to the GBP account.
    await tester.tap(find.byKey(const Key('entry-currency')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('select-USD')));
    await tester.pumpAndSettle();
    await keys(tester, '1 0');
    await tester.pumpAndSettle();
    expect(find.textContaining('≈ £7.50 · 1 USD = 0.75 GBP'), findsOneWidget);
    await tester.tap(find.byKey(const Key('entry-save')));
    await tester.pumpAndSettle();

    final ledgerId = db.listLedgers().single.id;
    final entry = db.listEntries(ledgerIds: <String>[ledgerId]).single;
    expect(entry.amountMinor, 750);
    expect(entry.currency, 'GBP');
    expect(entry.enteredAmountMinor, 1000);
    expect(entry.enteredCurrency, 'USD');
    expect(entry.baseAmountMinor, 750);
    expect(entry.parentCategoryName, 'Dining');
    expect(find.text('\$10.00'), findsOneWidget);

    // Home card: per-currency breakdown on demand.
    await tester.tap(find.byKey(const Key('home-by-currency')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-currency-breakdown')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('home-currency-breakdown')),
        matching: find.text('USD'),
      ),
      findsOneWidget,
    );
    expect(db.readPreferences()['home_by_currency'], 'true');
  });

  testWidgets(
    'an account holds a second currency, recorded without conversion',
    (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            fxClientProvider.overrideWithValue(rates),
          ],
          child: const AurumApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('welcome-locale-en')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('onboarding-start')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('currency-GBP')));
      await tester.tap(find.byKey(const Key('onboarding-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('onboarding-finish')));
      await tester.pumpAndSettle();
      final ledger = db.listLedgers().single;
      final account = db.listAccounts(ledger.id).single;

      // Add CNY to the account from its page.
      await tester.tap(find.text('Assets').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('account-${account.name}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Show menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('extra-currency-CNY')));
      await tester.tap(find.byKey(const Key('extra-currency-CNY')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('account-save')));
      await tester.tap(find.byKey(const Key('account-save')));
      await tester.pumpAndSettle();
      expect(db.listAccounts(ledger.id).single.currencies, <String>[
        'GBP',
        'CNY',
      ]);

      // Record ¥50 in that account: it goes straight into the CNY balance.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quick-entry-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('entry-currency')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('select-CNY')));
      await tester.pumpAndSettle();
      await keys(tester, '5 0');
      await tester.tap(find.byKey(const Key('category-Dining')));
      await tester.pumpAndSettle();
      expect(find.textContaining('≈'), findsNothing); // no conversion line
      await tester.tap(find.byKey(const Key('entry-save')));
      await tester.pumpAndSettle();

      final view = db.listAccounts(ledger.id).single;
      expect(view.balances['CNY'], -5000);
      expect(view.balanceMinor, 0);
      final entry = db.listEntries(ledgerIds: <String>[ledger.id]).single;
      expect(entry.currency, 'CNY');
      expect(entry.enteredCurrency, isNull);

      // The Assets list shows each currency's balance.
      await tester.tap(find.text('Assets').last);
      await tester.pumpAndSettle();
      expect(find.byKey(Key('balance-${account.name}-CNY')), findsOneWidget);
      // Net worth converts every currency into the ledger's (1 CNY = 0.75).
      expect(
        tester.widget<Amount>(find.byKey(const Key('net-worth'))).minor,
        -3750,
      );

      // Its page lists each entry in the currency it was recorded in.
      await tester.tap(find.byKey(Key('account-${account.name}')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(EntryTile),
          matching: find.text('−¥50.00'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('net worth waits for a rate, then counts every currency', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final store = BookStore(db, onChanged: () {});
    final ledger = store.createLedger(
      name: 'L',
      currency: 'GBP',
      chinese: false,
    );
    store.createAccount(
      ledgerId: ledger,
      name: 'Wise',
      type: AccountType.bank,
      currency: 'GBP',
      extraCurrencies: <String>['CNY'],
      openingBalanceMinor: -9431,
    );
    final wise = db.listAccounts(ledger).single.id;
    store.reconcile(accountId: wise, currency: 'CNY', balanceMinor: 81040);
    store.createAccount(
      ledgerId: ledger,
      name: 'Cash',
      type: AccountType.cash,
      currency: 'GBP',
      openingBalanceMinor: -133629,
    );
    db.writePreference('locale', 'en', now: DateTime.now());
    var online = false;
    final flaky = MockClient((request) async {
      if (!online) return http.Response('unavailable', 503);
      final to = request.url.queryParameters['symbols'];
      return http.Response(
        '{"base":"CNY","date":"2026-12-04","rates":{"$to":0.1}}',
        200,
      );
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          fxClientProvider.overrideWithValue(flaky),
        ],
        child: const AurumApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assets').last);
    await tester.pumpAndSettle();
    int netWorth() =>
        tester.widget<Amount>(find.byKey(const Key('net-worth'))).minor;

    // No rate: the main currency only, and a hint that says so.
    expect(netWorth(), -9431 - 133629);
    expect(find.byKey(const Key('net-worth-retry')), findsOneWidget);

    // Back online: ¥810.40 counts as £81.04, and the figure is the sum of
    // the rows (−£13.27 and −£1,336.29).
    online = true;
    await tester.tap(find.byKey(const Key('net-worth-retry')));
    await tester.pumpAndSettle();
    expect(netWorth(), -1327 - 133629);
    // Assets are the GBP part; CNY is listed with its value in GBP.
    Amount amount(String key) => tester.widget<Amount>(find.byKey(Key(key)));
    expect(amount('hero-assets').minor, -9431 - 133629);
    expect(amount('net-by-CNY').minor, 81040);
    expect(amount('net-by-CNY-in-base').minor, 8104);
  });
}
