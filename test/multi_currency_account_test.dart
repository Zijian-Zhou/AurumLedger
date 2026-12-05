import 'dart:convert';
import 'dart:typed_data';

import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/data/book_store.dart';
import 'package:accounting_app/data/exchange/entry_import.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Accounts that hold several currencies, each with its own balance.
void main() {
  late FinancialDatabase db;
  late BookStore store;
  late String ledger;
  late String food;
  final now = DateTime(2026, 3, 15, 9, 30);
  final day = DateTime(2026, 3, 10);

  setUp(() {
    db = FinancialDatabase.fromConnection(sqlite3.openInMemory());
    store = BookStore(db, onChanged: () {}, clock: () => now);
    ledger = store.createLedger(name: 'L', currency: 'GBP', chinese: false);
    food = db.listCategories(ledger, EventKind.expense).first.id;
  });
  tearDown(() => db.close());

  AccountView account(String id) =>
      db.listAccounts(ledger).singleWhere((a) => a.id == id);

  String wallet({int opening = 10000}) => store.createAccount(
    ledgerId: ledger,
    name: 'Wise',
    type: AccountType.bank,
    currency: 'GBP',
    extraCurrencies: <String>['CNY', 'gbp', 'USD'],
    openingBalanceMinor: opening,
  );

  void spend(String accountId, int minor, {String? currency}) => store.addEntry(
    EntryDraft(
      kind: EventKind.expense,
      amountMinor: minor,
      accountId: accountId,
      date: day,
      categoryId: food,
      currency: currency,
    ),
  );

  test('entries post in the chosen currency with separate balances', () {
    final id = wallet();
    expect(account(id).currencies, <String>['GBP', 'CNY', 'USD']);
    spend(id, 5000, currency: 'CNY');
    spend(id, 1250);

    final view = account(id);
    expect(view.balanceMinor, 10000 - 1250);
    expect(view.balances, <String, int>{'GBP': 8750, 'CNY': -5000, 'USD': 0});
    expect(db.accountBalanceMinor(id, currency: 'CNY'), -5000);
    final cny = db
        .listEntries(ledgerIds: <String>[ledger])
        .firstWhere((e) => e.currency == 'CNY');
    expect(cny.amountMinor, 5000);
    expect(cny.enteredCurrency, isNull); // recorded as is, not converted

    // A currency the account does not hold is refused.
    expect(() => spend(id, 100, currency: 'EUR'), throwsStateError);
  });

  test('changing the main currency keeps history and the opening balance', () {
    final id = wallet();
    spend(id, 5000, currency: 'CNY');
    store.setAccountCurrencies(
      id,
      currency: 'CNY',
      extraCurrencies: <String>['GBP'],
    );
    final view = account(id);
    expect(view.currency, 'CNY');
    expect(view.extraCurrencies, <String>['GBP']); // USD dropped (unused)
    expect(view.balanceMinor, -5000);
    expect(view.balances['GBP'], 10000); // opening stays in GBP

    // GBP holds the opening balance; CNY has entries: neither can go.
    expect(
      () => store.setAccountCurrencies(
        id,
        currency: 'CNY',
        extraCurrencies: const <String>[],
      ),
      throwsA(
        isA<AccountCurrencyInUse>().having(
          (e) => e.currencies,
          'currencies',
          <String>['GBP'],
        ),
      ),
    );
    expect(
      () => store.setAccountCurrencies(
        id,
        currency: 'GBP',
        extraCurrencies: const <String>[],
      ),
      throwsA(isA<AccountCurrencyInUse>()),
    );
    expect(account(id).currency, 'CNY'); // rejected changes leave it as is
  });

  test('a single-currency account can switch when unused', () {
    final id = store.createAccount(
      ledgerId: ledger,
      name: 'Card',
      type: AccountType.bank,
      currency: 'GBP',
    );
    store.setAccountCurrencies(
      id,
      currency: 'EUR',
      extraCurrencies: const <String>[],
    );
    expect(account(id).currencies, <String>['EUR']);
    expect(account(id).balances, <String, int>{'EUR': 0});
  });

  test('reconciling adjusts only the chosen currency', () {
    final id = wallet();
    spend(id, 5000, currency: 'CNY');
    store.reconcile(accountId: id, currency: 'CNY', balanceMinor: -4000);
    expect(account(id).balances['CNY'], -4000);
    expect(account(id).balanceMinor, 10000);
    expect(
      () => store.reconcile(accountId: id, currency: 'EUR', balanceMinor: 1),
      throwsStateError,
    );
  });

  test('transfers move a held currency, converting only when needed', () {
    final id = wallet();
    final alipay = store.createAccount(
      ledgerId: ledger,
      name: 'Alipay',
      type: AccountType.eWallet,
      currency: 'CNY',
    );
    final bank = store.createAccount(
      ledgerId: ledger,
      name: 'Bank',
      type: AccountType.bank,
      currency: 'GBP',
    );
    // CNY to a CNY account: same currency, no received amount needed.
    store.addEntry(
      EntryDraft(
        kind: EventKind.transferOut,
        amountMinor: 30000,
        accountId: id,
        toAccountId: alipay,
        date: day,
        currency: 'CNY',
      ),
    );
    expect(account(id).balances['CNY'], -30000);
    expect(account(alipay).balanceMinor, 30000);

    // CNY to a GBP-only account: received in GBP.
    store.addEntry(
      EntryDraft(
        kind: EventKind.transferOut,
        amountMinor: 9000,
        accountId: alipay,
        toAccountId: bank,
        toAmountMinor: 1000,
        date: day,
      ),
    );
    expect(account(bank).balanceMinor, 1000);

    // Into a multi-currency account, in a chosen currency it holds.
    store.addEntry(
      EntryDraft(
        kind: EventKind.transferOut,
        amountMinor: 500,
        accountId: bank,
        toAccountId: id,
        toAmountMinor: 640,
        toCurrency: 'USD',
        date: day,
      ),
    );
    expect(account(id).balances['USD'], 640);

    // Duplicating keeps both currencies.
    final transfer = db
        .listEntries(ledgerIds: <String>[ledger])
        .firstWhere(
          (e) => e.kind == EventKind.transferOut && e.accountId == id,
        );
    store.duplicateEntry(transfer);
    expect(account(id).balances['CNY'], -60000);
    expect(account(alipay).balanceMinor, 60000 - 9000);
  });

  test('migration 4 -> 5 keeps existing accounts single-currency', () {
    final connection = sqlite3.openInMemory()
      ..execute('PRAGMA foreign_keys = ON');
    for (var version = 1; version <= 4; version++) {
      connection.execute(FinancialDatabase.migrationScript(version));
    }
    connection
      ..execute(
        "INSERT INTO ledger(id,name,base_currency,created_at,updated_at) VALUES('l','L','GBP','x','x')",
      )
      ..execute(
        "INSERT INTO account(id,ledger_id,name,type,currency,opening_balance_minor,opening_date,created_at,updated_at) VALUES('a','l','Bank','bank','GBP',1234,'x','x','x')",
      )
      ..userVersion = 4;
    final upgraded = FinancialDatabase.fromConnection(connection);
    expect(connection.userVersion, FinancialDatabase.schemaVersion);
    final view = upgraded.listAccounts('l').single;
    expect(view.currencies, <String>['GBP']);
    expect(view.balances, <String, int>{'GBP': 1234});
  });

  test('backups keep account currencies; old backups restore', () {
    final id = wallet();
    spend(id, 5000, currency: 'CNY');
    final json = db.exportSnapshotJson();
    final copy = FinancialDatabase.fromConnection(sqlite3.openInMemory())
      ..restoreSnapshotJson(json);
    final restored = copy.listAccounts(ledger).single;
    expect(restored.currencies, <String>['GBP', 'CNY', 'USD']);
    expect(restored.balances['CNY'], -5000);

    // A schema-4 backup has no account currency columns.
    final old = jsonDecode(json) as Map<String, Object?>;
    old['schema_version'] = 4;
    for (final row
        in (old['tables']! as Map<String, Object?>)['account']!
            as List<Object?>) {
      (row! as Map<String, Object?>)
        ..remove('extra_currencies')
        ..remove('opening_currency');
    }
    final legacy = FinancialDatabase.fromConnection(sqlite3.openInMemory())
      ..restoreSnapshotJson(jsonEncode(old));
    expect(legacy.listAccounts(ledger).single.currencies, <String>['GBP']);
    // The CNY entries still count, in their own currency.
    expect(legacy.listAccounts(ledger).single.balances['CNY'], -5000);
  });

  group('import', () {
    ImportPlan plan(String csv) {
      final source = ImportSource.read(
        'wallet.csv',
        Uint8List.fromList(utf8.encode(csv)),
      );
      final view = db.listLedgers().single;
      return ImportPlanner(db).plan(source, ImportMapping.detect(source), view);
    }

    test('a new account gets every currency its rows use', () {
      final result = plan(
        'date,amount,currency,account,category\n'
        '2026-03-01,-3.40,GBP,Revolut,Coffee\n'
        '2026-03-02,-20.00,CNY,Revolut,Coffee\n'
        '2026-03-03,-1.00,GBP,Revolut,Coffee\n',
      );
      expect(result.readyCount, 3);
      expect(result.newAccounts.single.currencies, <String>['GBP', 'CNY']);
      store.commitImport(result, fallbackCategoryName: 'Other');
      final revolut = db
          .listAccounts(ledger)
          .singleWhere((a) => a.name == 'Revolut');
      expect(revolut.balances, <String, int>{'GBP': -440, 'CNY': -2000});
    });

    test('an existing account gains the currencies its rows use', () {
      final id = wallet();
      final result = plan(
        'date,amount,currency,account,category\n'
        '2026-03-01,-20.00,CNY,Wise,Coffee\n'
        '2026-03-02,-5.00,EUR,Wise,Coffee\n'
        '2026-03-03,-1.00,EUR,Wise,Coffee\n',
      );
      expect(result.readyCount, 3);
      expect(result.addedCurrencies.single.account.id, id);
      expect(result.addedCurrencies.single.currencies, <String>['EUR']);
      store.commitImport(result, fallbackCategoryName: 'Other');
      expect(account(id).currencies, <String>['GBP', 'CNY', 'USD', 'EUR']);
      expect(account(id).balances['EUR'], -600);
      expect(account(id).balances['CNY'], -2000);
    });
  });
}
