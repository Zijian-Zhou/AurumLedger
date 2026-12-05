import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/data/book_store.dart';
import 'package:accounting_app/data/sample_data.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late FinancialDatabase db;
  late BookStore store;
  var changes = 0;
  final now = DateTime(2026, 3, 15, 9, 30);

  setUp(() {
    changes = 0;
    db = FinancialDatabase.fromConnection(sqlite3.openInMemory());
    store = BookStore(db, onChanged: () => changes++, clock: () => now);
  });
  tearDown(() => db.close());

  String account(
    String ledger,
    String name,
    AccountType type, [
    int open = 0,
  ]) => store.createAccount(
    ledgerId: ledger,
    name: name,
    type: type,
    currency: 'GBP',
    openingBalanceMinor: open,
  );

  test('ledger setup creates localized presets and notifies', () {
    final id = store.createLedger(
      name: '日常',
      currency: 'cny',
      chinese: true,
      accountName: '银行卡',
    );
    expect(changes, 1);
    expect(db.listLedgers().single.baseCurrency, 'CNY');
    final expense = db.listCategories(id, EventKind.expense);
    expect(expense.first.name, '餐饮');
    expect(expense.first.icon, 'food');
    expect(db.listCategories(id, EventKind.income).first.name, '工资');
  });

  test('note suggestions: one per note, prefix first, then most used', () {
    final ledger = store.createLedger(
      name: 'L',
      currency: 'GBP',
      chinese: false,
    );
    final bank = account(ledger, 'Bank', AccountType.bank);
    final food = db.listCategories(ledger, EventKind.expense).first.id;
    void add(String note, int minor, {int day = 1, EventKind? kind}) =>
        store.addEntry(
          EntryDraft(
            kind: kind ?? EventKind.expense,
            amountMinor: minor,
            accountId: bank,
            date: DateTime(2026, 3, day),
            categoryId: kind == null
                ? food
                : db.listCategories(ledger, kind).first.id,
            note: note,
          ),
        );
    add('Iced coffee', 350);
    add('Coffee beans', 900, day: 2);
    add('Coffee beans', 950, day: 5);
    add('Coffee 50%', 200);
    add('coffee refund', 100, kind: EventKind.income);

    List<String> notes(String q) => db
        .noteSuggestions(ledgerId: ledger, kind: EventKind.expense, query: q)
        .map((e) => '${e.note}:${e.amountMinor.abs()}')
        .toList();

    // Prefix matches first; the most used before the rest; the latest
    // amount of each note; income notes are not offered for expenses.
    expect(notes('cof'), <String>[
      'Coffee beans:950',
      'Coffee 50%:200',
      'Iced coffee:350',
    ]);
    expect(notes('50%'), <String>['Coffee 50%:200']); // % is literal
    expect(notes('  '), isEmpty);
    expect(notes('tea'), isEmpty);
  });

  test('paying a credit card reduces what is owed, not net worth', () {
    final ledger = store.createLedger(
      name: 'L',
      currency: 'GBP',
      chinese: false,
    );
    final bank = account(ledger, 'Bank', AccountType.bank, 100000);
    final card = account(ledger, 'Card', AccountType.credit);
    final food = db.listCategories(ledger, EventKind.expense).first.id;
    store.addEntry(
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: 5000,
        accountId: card,
        date: Dates.dateOnly(now),
        categoryId: food,
      ),
    );
    expect(db.accountBalanceMinor(card), 5000); // owed
    store.addEntry(
      EntryDraft(
        kind: EventKind.transferOut,
        amountMinor: 5000,
        accountId: bank,
        toAccountId: card,
        date: Dates.dateOnly(now),
      ),
    );
    expect(db.accountBalanceMinor(card), 0);
    expect(db.accountBalanceMinor(bank), 95000);
    final entries = db.listEntries(ledgerIds: <String>[ledger]);
    final repayment = entries.firstWhere(
      (e) => e.kind == EventKind.cardRepayment,
    );
    expect(repayment.direction, 0);
    expect(repayment.movementEnds, ('Bank', 'Card'));
    // Expense counted once; repayment is not an expense (FIN-005).
    final totals = db.periodTotals(
      ledgerIds: <String>[ledger],
      currency: 'GBP',
      fromDate: '2026-03-01',
      toDate: '2026-04-01',
    );
    expect(totals.expenseMinor, 5000);

    expect(
      () => store.addEntry(
        EntryDraft(
          kind: EventKind.transferOut,
          amountMinor: 100,
          accountId: card,
          toAccountId: bank,
          date: Dates.dateOnly(now),
        ),
      ),
      throwsStateError,
    );
  });

  test('loan borrowing and repayment move principal only', () {
    final ledger = store.createLedger(
      name: 'L',
      currency: 'GBP',
      chinese: false,
    );
    final bank = account(ledger, 'Bank', AccountType.bank);
    final loan = account(ledger, 'Loan', AccountType.debt);
    store.addEntry(
      EntryDraft(
        kind: EventKind.transferOut,
        amountMinor: 30000,
        accountId: loan,
        toAccountId: bank,
        date: Dates.dateOnly(now),
      ),
    );
    expect(db.accountBalanceMinor(bank), 30000);
    expect(db.accountBalanceMinor(loan), 30000);
    store.addEntry(
      EntryDraft(
        kind: EventKind.transferOut,
        amountMinor: 10000,
        accountId: bank,
        toAccountId: loan,
        date: Dates.dateOnly(now),
      ),
    );
    expect(db.accountBalanceMinor(loan), 20000);
    expect(
      db
          .periodTotals(
            ledgerIds: <String>[ledger],
            currency: 'GBP',
            fromDate: '2026-03-01',
            toDate: '2026-04-01',
          )
          .netMinor,
      0,
    );
  });

  test('editing keeps time of day and moves the local date', () {
    final ledger = store.createLedger(
      name: 'L',
      currency: 'GBP',
      chinese: false,
      accountName: 'Bank',
    );
    final bank = db.listAccounts(ledger).single.id;
    final food = db.listCategories(ledger, EventKind.expense).first.id;
    store.addEntry(
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: 1000,
        accountId: bank,
        date: DateTime(2026, 3, 15),
        categoryId: food,
      ),
    );
    final original = db.listEntries(ledgerIds: <String>[ledger]).single;
    store.updateEntry(
      original,
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: 1200,
        accountId: bank,
        date: DateTime(2026, 3, 14),
        categoryId: food,
      ),
    );
    final edited = db.listEntries(ledgerIds: <String>[ledger]).single;
    expect(edited.localDate, '2026-03-14');
    expect(edited.occurredAt.toLocal().hour, 9);
    expect(edited.revision, 2);
    expect(db.accountBalanceMinor(bank), -1200);
  });

  test('sample data is internally consistent', () {
    final ledger = seedSampleData(store, chinese: false);
    final range = DateRange.month(now);
    final totals = db.periodTotals(
      ledgerIds: <String>[ledger],
      currency: 'GBP',
      fromDate: range.fromKey,
      toDate: range.toKey,
    );
    final categories = db.categoryTotals(
      ledgerIds: <String>[ledger],
      currency: 'GBP',
      kind: EventKind.expense,
      fromDate: range.fromKey,
      toDate: range.toKey,
    );
    expect(totals.expenseMinor, greaterThan(0));
    expect(
      categories.fold<int>(0, (sum, c) => sum + c.totalMinor),
      totals.expenseMinor,
    );
    // Every account balance equals opening + its postings.
    for (final account in db.listAccounts(ledger)) {
      expect(db.accountBalanceMinor(account.id), account.balanceMinor);
    }
  });
}
