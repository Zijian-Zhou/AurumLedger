import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/core/money/exact_money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Covers the schema-2 everyday operations the UI depends on: edits, deletes,
/// list folding of transfers and local-date aggregation.
void main() {
  const tz = 'Europe/London';
  final at = DateTime.utc(2026, 3, 10, 12);

  late FinancialDatabase db;

  setUp(() {
    db = FinancialDatabase.fromConnection(sqlite3.openInMemory());
    for (final ledger in <(String, String)>[('home', 'GBP'), ('trip', 'CNY')]) {
      db.createLedger(
        id: ledger.$1,
        name: ledger.$1,
        baseCurrency: ledger.$2,
        now: at,
      );
    }
    void account(String id, String ledger, String currency, AccountType type) {
      db.createAccount(
        id: id,
        ledgerId: ledger,
        name: id,
        type: type,
        currency: currency,
        openingBalanceMinor: 100000,
        openingDate: at,
        now: at,
      );
    }

    account('bank', 'home', 'GBP', AccountType.bank);
    account('cash', 'home', 'GBP', AccountType.cash);
    account('card', 'home', 'GBP', AccountType.credit);
    account('alipay', 'trip', 'CNY', AccountType.eWallet);
    db
      ..createCategory(
        id: 'food',
        ledgerId: 'home',
        name: 'Food',
        type: EventKind.expense,
        icon: 'food',
        color: 0xFFE17B73,
        now: at,
      )
      ..createCategory(
        id: 'coffee',
        ledgerId: 'home',
        name: 'Coffee',
        type: EventKind.expense,
        parentId: 'food',
        now: at,
      )
      ..createCategory(
        id: 'rent',
        ledgerId: 'home',
        name: 'Rent',
        type: EventKind.expense,
        now: at,
      )
      ..createCategory(
        id: 'salary',
        ledgerId: 'home',
        name: 'Salary',
        type: EventKind.income,
        now: at,
      );
  });

  tearDown(() => db.close());

  void expense(
    String id,
    String category,
    String amount, {
    String date = '2026-03-10',
    String account = 'bank',
    String? note,
  }) {
    db.recordExpense(
      eventId: id,
      ledgerId: 'home',
      accountId: account,
      amount: Money.parse(amount, 'GBP'),
      occurredAt: DateTime.parse('${date}T12:00:00Z'),
      localDate: date,
      timezone: tz,
      splits: <String, int>{category: Money.parse(amount, 'GBP').minorUnits},
      note: note,
    );
  }

  test('migration 1 -> 2 preserves populated data and adds new columns', () {
    final raw = sqlite3.openInMemory()
      ..execute(FinancialDatabase.migrationScript(1))
      ..userVersion = 1
      ..execute(
        "INSERT INTO ledger(id,name,base_currency,created_at,updated_at) VALUES('l','L','GBP','t','t')",
      )
      ..execute(
        "INSERT INTO account(id,ledger_id,name,type,currency,opening_balance_minor,opening_date,created_at,updated_at) VALUES('a','l','A','bank','GBP',500,'t','t','t')",
      )
      ..execute(
        "INSERT INTO financial_event(id,ledger_id,kind,amount_minor,currency,occurred_at,local_date,timezone,status,created_at,updated_at) VALUES('e','l','expense',120,'GBP','2026-01-01T00:00:00Z','2026-01-01','UTC','active','t','t')",
      )
      ..execute(
        "INSERT INTO account_posting(id,event_id,account_id,ledger_id,amount_minor,currency,posting_role) VALUES('p','e','a','l',-120,'GBP','expense')",
      );
    final upgraded = FinancialDatabase.fromConnection(raw);
    expect(raw.userVersion, FinancialDatabase.schemaVersion);
    expect(upgraded.accountBalanceMinor('a'), 380);
    final entries = upgraded.listEntries(ledgerIds: <String>['l']);
    expect(entries.single.note, isNull);
    expect(entries.single.amountMinor, 120);
    upgraded.writePreference('theme', 'dark', now: at);
    expect(upgraded.readPreferences(), <String, String>{'theme': 'dark'});
    upgraded.close();
  });

  test('deleting an expense restores the balance and is audited', () {
    expense('e1', 'food', '12.34');
    expect(db.accountBalanceMinor('bank'), 100000 - 1234);
    db.deleteEvent('e1', now: at);
    expect(db.accountBalanceMinor('bank'), 100000);
    expect(db.listEntries(ledgerIds: <String>['home']), isEmpty);
    expect(() => db.deleteEvent('e1', now: at), throwsStateError);
    expect(db.rowCount('change_log'), 2);
  });

  test('revising an expense moves money between accounts exactly once', () {
    expense('e1', 'food', '20.00', note: ' lunch ');
    db.reviseClassified(
      eventId: 'e1',
      newEventId: 'e2',
      accountId: 'cash',
      kind: EventKind.expense,
      amount: Money.parse('25.50', 'GBP'),
      occurredAt: at,
      localDate: '2026-03-11',
      timezone: tz,
      splits: const <String, int>{'rent': 2550},
      note: 'dinner',
      now: at,
    );
    expect(db.accountBalanceMinor('bank'), 100000);
    expect(db.accountBalanceMinor('cash'), 100000 - 2550);
    final entry = db.listEntries(ledgerIds: <String>['home']).single;
    expect(entry.id, 'e2');
    expect(entry.revision, 2);
    expect(entry.note, 'dinner');
    expect(entry.categoryId, 'rent');
    expect(entry.localDate, '2026-03-11');
  });

  test('an expense with an active refund cannot be deleted or revised', () {
    expense('e1', 'food', '50.00');
    db.recordRefund(
      eventId: 'r1',
      linkId: 'l1',
      originalExpenseId: 'e1',
      accountId: 'bank',
      amount: Money.parse('20.00', 'GBP'),
      occurredAt: at,
      localDate: '2026-03-10',
      timezone: tz,
    );
    expect(() => db.deleteEvent('e1', now: at), throwsStateError);
    db.deleteEvent('r1', now: at);
    // A deleted refund no longer counts toward the cumulative refund cap.
    db.recordRefund(
      eventId: 'r2',
      linkId: 'l2',
      originalExpenseId: 'e1',
      accountId: 'bank',
      amount: Money.parse('50.00', 'GBP'),
      occurredAt: at,
      localDate: '2026-03-10',
      timezone: tz,
    );
    expect(db.accountBalanceMinor('bank'), 100000);
  });

  test('a transfer lists once with its fee and deletes atomically', () {
    db.createTransfer(
      groupId: 'g',
      sourceEventId: 'out',
      destinationEventId: 'in',
      sourceLedgerId: 'home',
      sourceAccountId: 'bank',
      sourceAmount: Money.parse('100.00', 'GBP'),
      destinationLedgerId: 'trip',
      destinationAccountId: 'alipay',
      destinationAmount: Money.parse('930.00', 'CNY'),
      exactRate: '9.3',
      occurredAt: at,
      localDate: '2026-03-10',
      timezone: tz,
      feeEventId: 'fee',
      fee: Money.parse('1.00', 'GBP'),
      note: 'travel money',
    );
    final both = db.listEntries(ledgerIds: <String>['home', 'trip']);
    expect(both, hasLength(1));
    expect(both.single.kind, EventKind.transferOut);
    expect(both.single.counterAccountName, 'alipay');
    expect(both.single.counterAmountMinor, 93000);
    expect(both.single.feeMinor, 100);
    expect(both.single.note, 'travel money');
    // The trip ledger alone sees the incoming leg.
    final trip = db.listEntries(ledgerIds: <String>['trip']).single;
    expect(trip.kind, EventKind.transferIn);
    expect(trip.counterAccountName, 'bank');
    expect(db.findEntry('in')!.id, 'out');
    // Only the fee is ordinary expense.
    final totals = db.periodTotals(
      ledgerIds: <String>['home'],
      currency: 'GBP',
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(totals.expenseMinor, 100);
    expect(totals.incomeMinor, 0);

    db.deleteEvent('in', now: at);
    expect(db.accountBalanceMinor('bank'), 100000);
    expect(db.accountBalanceMinor('alipay'), 100000);
    expect(db.listEntries(ledgerIds: <String>['home', 'trip']), isEmpty);
  });

  test('local-date aggregation, categories and search agree', () {
    expense('a', 'food', '10.00', date: '2026-03-01', note: 'Groceries');
    expense('b', 'coffee', '3.50', date: '2026-03-01');
    expense('c', 'rent', '900.00', date: '2026-03-02');
    expense('d', 'food', '7.00', date: '2026-04-01');
    db.recordIncome(
      eventId: 'i',
      ledgerId: 'home',
      accountId: 'bank',
      amount: Money.parse('2500.00', 'GBP'),
      occurredAt: at,
      localDate: '2026-03-25',
      timezone: tz,
      splits: const <String, int>{'salary': 250000},
    );
    final days = db.dailyTotals(
      ledgerIds: <String>['home'],
      currency: 'GBP',
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(days.map((day) => day.localDate), <String>[
      '2026-03-01',
      '2026-03-02',
      '2026-03-25',
    ]);
    expect(days.first.expenseMinor, 1350);
    expect(days.first.count, 2);
    final month = db.periodTotals(
      ledgerIds: <String>['home'],
      currency: 'GBP',
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(month.expenseMinor, 91350);
    expect(month.incomeMinor, 250000);
    expect(month.netMinor, 250000 - 91350);

    final categories = db.categoryTotals(
      ledgerIds: <String>['home'],
      currency: 'GBP',
      kind: EventKind.expense,
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    // Coffee rolls up into its Food parent; parts sum to the month total.
    expect(categories.map((c) => (c.categoryId, c.totalMinor)), <(String, int)>[
      ('rent', 90000),
      ('food', 1350),
    ]);
    expect(
      categories.fold<int>(0, (sum, c) => sum + c.totalMinor),
      month.expenseMinor,
    );

    final monthly = db.monthlyTotals(
      ledgerIds: <String>['home'],
      currency: 'GBP',
      fromDate: '2026-01-01',
      toDate: '2026-05-01',
    );
    expect(monthly.keys, <String>['2026-03', '2026-04']);
    expect(monthly['2026-04']!.expenseMinor, 700);

    expect(
      db.listEntries(ledgerIds: <String>['home'], search: 'grocer').single.id,
      'a',
    );
    expect(
      db
          .listEntries(ledgerIds: <String>['home'], categoryId: 'food')
          .map((e) => e.id),
      <String>['d', 'b', 'a'],
    );
    expect(
      db.listEntries(ledgerIds: <String>['home'], search: '100%'),
      isEmpty,
    );
  });

  test('account type cannot flip between asset and liability', () {
    expect(
      () => db.updateAccount(
        id: 'bank',
        name: 'x',
        type: AccountType.credit,
        now: at,
      ),
      throwsStateError,
    );
    db.updateAccount(
      id: 'bank',
      name: 'Main',
      type: AccountType.debit,
      now: at,
    );
    expect(
      db.listAccounts('home').firstWhere((a) => a.id == 'bank').name,
      'Main',
    );
  });
}
