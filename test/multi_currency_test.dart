import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/data/book_store.dart';
import 'package:accounting_app/data/fx/fx_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqlite3/sqlite3.dart';

/// Fake rate provider: `rates['USD/GBP'] = '0.75'`; throws while offline.
class FakeRates {
  bool online = true;
  final rates = <String, String>{};
  final requests = <Uri>[];

  http.Client get client => MockClient((request) async {
    requests.add(request.url);
    if (!online) throw http.ClientException('offline');
    if (request.url.host != 'api.frankfurter.dev') {
      return http.Response('{}', 404);
    }
    final from = request.url.queryParameters['base'];
    final to = request.url.queryParameters['symbols'];
    final rate = rates['$from/$to'];
    if (rate == null) return http.Response('{"message":"not found"}', 404);
    return http.Response(
      '{"amount":1.0,"base":"$from","date":"2026-03-13","rates":{"$to":$rate}}',
      200,
    );
  });
}

void main() {
  late FinancialDatabase db;
  late BookStore store;
  late FxService fx;
  late FakeRates rates;
  late DateTime clock;

  setUp(() {
    clock = DateTime(2026, 3, 15, 9, 30);
    db = FinancialDatabase.fromConnection(sqlite3.openInMemory());
    store = BookStore(db, onChanged: () {}, clock: () => clock);
    rates = FakeRates();
    fx = FxService(
      db,
      client: rates.client,
      onChanged: () {},
      clock: () => clock,
    );
  });
  tearDown(() => db.close());

  String ledger({String base = 'GBP', List<String> extra = const ['USD']}) =>
      store.createLedger(
        name: 'Trip',
        currency: base,
        extraCurrencies: extra,
        chinese: false,
        accountName: 'Card',
      );

  String category(String ledgerId) =>
      db.listCategories(ledgerId, EventKind.expense).first.id;

  test('exact conversion and rate literals', () {
    expect(FxMath.convert(1000, 'USD', 'GBP', '0.7722'), 772);
    expect(FxMath.convert(1000, 'JPY', 'GBP', '0.0052'), 520);
    expect(FxMath.convert(125, 'GBP', 'JPY', '200'), 250);
    // Half-even: 0.5 rounds to the even neighbour.
    expect(FxMath.convert(1, 'GBP', 'GBP', '0.5'), 0);
    expect(FxMath.convert(3, 'GBP', 'GBP', '0.5'), 2);
    expect(FxMath.plainDecimal('1.5e-3'), '0.0015');
    expect(FxMath.plainDecimal('2E2'), '200');
    expect(FxMath.plainDecimal('8.6376'), '8.6376');
    expect(FxMath.rateIn('{"rates":{"GBP":0.77225}}', 'GBP'), '0.77225');
  });

  test('ledger keeps secondary currencies, never the base', () {
    final id = ledger(extra: <String>['USD', 'GBP', 'EUR', 'USD']);
    final view = db.listLedgers().single;
    expect(view.id, id);
    expect(view.extraCurrencies, <String>['USD', 'EUR']);
    expect(view.currencies, <String>['GBP', 'USD', 'EUR']);
    store.setLedgerCurrencies(id, <String>[]);
    expect(db.listLedgers().single.isMultiCurrency, isFalse);
  });

  test('offline entry uses the last rate and is recomputed online', () async {
    final id = ledger();
    final account = db.listAccounts(id).single;
    // A rate was seen once while online.
    rates.rates['USD/GBP'] = '0.80';
    final first = await fx.quote('USD', 'GBP', clock);
    expect(first!.stale, isFalse);

    // Offline later: the last known rate is used and marked stale.
    rates.online = false;
    clock = clock.add(const Duration(hours: 1));
    final offline = await fx.quote('USD', 'GBP', clock);
    expect(offline!.stale, isTrue);
    expect(offline.rate, '0.8');
    final eventId = store.addEntry(
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: offline.convert(1000),
        enteredMinor: 1000,
        enteredCurrency: 'USD',
        fxRate: offline.rate,
        fxPending: offline.stale,
        accountId: account.id,
        date: clock,
        categoryId: category(id),
      ),
    );
    var entry = db.findEntry(eventId)!;
    expect(entry.amountMinor, 800);
    expect(entry.baseAmountMinor, 800);
    expect(entry.fxPending, isTrue);
    expect(db.listAccounts(id).single.balanceMinor, -800);

    // Still offline: nothing changes.
    expect(await fx.settle(), 0);

    // Back online with a new rate: amount, posting, split and base follow.
    rates
      ..online = true
      ..rates['USD/GBP'] = '0.75';
    clock = clock.add(const Duration(minutes: 5));
    expect(await fx.settle(), 1);
    entry = db.findEntry(eventId)!;
    expect(entry.amountMinor, 750);
    expect(entry.baseAmountMinor, 750);
    expect(entry.enteredAmountMinor, 1000);
    expect(entry.fxRate, '0.75');
    expect(entry.fxPending, isFalse);
    expect(db.listAccounts(id).single.balanceMinor, -750);
    final month = db.periodTotals(
      ledgerIds: <String>[id],
      currency: 'GBP',
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(month.expenseMinor, 750);
    expect(month.otherCurrencyCount, 0);
    final split = db.categoryTotals(
      ledgerIds: <String>[id],
      currency: 'GBP',
      kind: EventKind.expense,
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(split.single.totalMinor, 750);
    // By currency: the entry counts as typed.
    final byCurrency = db.currencyTotals(
      ledgerIds: <String>[id],
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(byCurrency.single.currency, 'USD');
    expect(byCurrency.single.expenseMinor, 1000);
  });

  test('a pair never seen offline has no rate', () async {
    rates.online = false;
    expect(await fx.quote('USD', 'JPY', clock), isNull);
  });

  test('past dates use that day\'s rate, cached locally', () async {
    rates.rates['USD/GBP'] = '0.70';
    final past = DateTime(2026, 2, 2);
    final quote = await fx.quote('USD', 'GBP', past);
    expect(quote!.effectiveDate, '2026-02-02');
    expect(rates.requests.single.path, '/v1/2026-02-02');
    rates.online = false;
    final again = await fx.quote('USD', 'GBP', past);
    expect(again!.stale, isFalse);
    expect(rates.requests, hasLength(1));
  });

  test('foreign-currency account entries get a base amount', () async {
    final id = ledger();
    final usd = store.createAccount(
      ledgerId: id,
      name: 'Dollar card',
      type: AccountType.bank,
      currency: 'USD',
    );
    store.addEntry(
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: 2000,
        accountId: usd,
        date: clock,
        categoryId: category(id),
      ),
    );
    var totals = db.periodTotals(
      ledgerIds: <String>[id],
      currency: 'GBP',
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(totals.expenseMinor, 0);
    expect(totals.otherCurrencyCount, 1);
    rates.rates['USD/GBP'] = '0.8';
    expect(await fx.settle(), 1);
    totals = db.periodTotals(
      ledgerIds: <String>[id],
      currency: 'GBP',
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(totals.expenseMinor, 1600);
    expect(totals.otherCurrencyCount, 0);
  });

  test('changing the base currency re-converts every entry', () async {
    final id = ledger(extra: const <String>[]);
    final account = db.listAccounts(id).single;
    store.addEntry(
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: 1000,
        accountId: account.id,
        date: clock,
        categoryId: category(id),
      ),
    );
    store.setLedgerCurrencies(id, const <String>[], baseCurrency: 'USD');
    final view = db.listLedgers().single;
    expect(view.baseCurrency, 'USD');
    expect(view.extraCurrencies, <String>['GBP']);
    rates.rates['GBP/USD'] = '1.25';
    expect(await fx.settle(), 1);
    final totals = db.periodTotals(
      ledgerIds: <String>[id],
      currency: 'USD',
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(totals.expenseMinor, 1250);
    // The account itself is unchanged.
    expect(db.listAccounts(id).single.balanceMinor, -1000);
  });

  test('subcategory entries roll up to their parent in statistics', () {
    final id = ledger(extra: const <String>[]);
    final parent = db
        .listCategories(id, EventKind.expense)
        .firstWhere((c) => c.parentId == null);
    final child = store.createCategory(
      ledgerId: id,
      name: 'Breakfast',
      kind: EventKind.expense,
      icon: 'food',
      color: 0xFF000000,
      parentId: parent.id,
    );
    final eventId = store.addEntry(
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: 450,
        accountId: db.listAccounts(id).single.id,
        date: clock,
        categoryId: child,
      ),
    );
    final entry = db.findEntry(eventId)!;
    expect(entry.categoryName, 'Breakfast');
    expect(entry.parentCategoryName, parent.name);
    final totals = db.categoryTotals(
      ledgerIds: <String>[id],
      currency: 'GBP',
      kind: EventKind.expense,
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(totals.single.categoryId, parent.id);
    expect(totals.single.totalMinor, 450);
  });

  test('migration 3 -> 4 backfills base amounts', () {
    final connection = sqlite3.openInMemory()
      ..execute('PRAGMA foreign_keys = ON')
      ..execute(FinancialDatabase.migrationScript(1))
      ..execute(FinancialDatabase.migrationScript(2))
      ..execute(FinancialDatabase.migrationScript(3))
      ..execute(
        "INSERT INTO ledger(id,name,base_currency,created_at,updated_at) VALUES('l','L','GBP','x','x')",
      )
      ..execute(
        "INSERT INTO financial_event(id,ledger_id,kind,amount_minor,currency,occurred_at,local_date,timezone,status,created_at,updated_at) VALUES('a','l','expense',500,'GBP','x','2026-03-01','UTC','active','x','x'),('b','l','expense',700,'USD','x','2026-03-01','UTC','active','x','x')",
      )
      ..userVersion = 3;
    final db4 = FinancialDatabase.fromConnection(connection);
    expect(connection.userVersion, FinancialDatabase.schemaVersion);
    final rows = connection.select(
      'SELECT id,base_amount_minor FROM financial_event ORDER BY id',
    );
    expect(rows.map((r) => r['base_amount_minor']), <Object?>[500, null]);
    expect(db4.listLedgers().single.extraCurrencies, isEmpty);
  });

  test('default categories follow the display language', () {
    final id = store.createLedger(
      name: 'L',
      currency: 'GBP',
      chinese: true,
      accountName: 'Card',
    );
    // A renamed default keeps the user's name.
    final dining = db
        .listCategories(id, EventKind.expense)
        .firstWhere((c) => c.name == '餐饮');
    store.updateCategory(
      id: dining.id,
      name: '吃饭',
      icon: 'food',
      color: 0xFF000000,
    );
    expect(store.localizeDefaultCategories(chinese: false), greaterThan(10));
    final names = db.listCategories(id, EventKind.expense).map((c) => c.name);
    expect(names, containsAll(<String>['Groceries', 'Transport', 'Other']));
    expect(names, contains('吃饭'));
    expect(names.where((n) => RegExp('[\u4e00-\u9fff]').hasMatch(n)), <String>[
      '吃饭',
    ]);
    // Idempotent, and reversible.
    expect(store.localizeDefaultCategories(chinese: false), 0);
    store.localizeDefaultCategories(chinese: true);
    expect(
      db.listCategories(id, EventKind.income).map((c) => c.name),
      contains('工资'),
    );
  });
}
