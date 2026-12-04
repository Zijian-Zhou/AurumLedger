import 'dart:io';

import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/core/money/exact_money.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const timezone = 'Europe/London';
  final key = Uint8List.fromList(List<int>.generate(32, (index) => index + 7));
  final testRoot = Directory('.dart_tool/test-data/phase01');

  FinancialDatabase openFresh(String name) {
    testRoot.createSync(recursive: true);
    final file = File('${testRoot.path}/$name.db');
    if (file.existsSync()) file.deleteSync();
    return FinancialDatabase.open(path: file.path, key: key);
  }

  void seedLedger(
    FinancialDatabase database, {
    String ledgerId = 'ledger-gbp',
    String accountId = 'cash-gbp',
    AccountType type = AccountType.bank,
    String currency = 'GBP',
    int opening = 0,
  }) {
    final now = DateTime.utc(2026, 1, 1);
    database.createLedger(
      id: ledgerId,
      name: ledgerId,
      baseCurrency: currency,
      now: now,
    );
    database.createAccount(
      id: accountId,
      ledgerId: ledgerId,
      name: accountId,
      type: type,
      currency: currency,
      openingBalanceMinor: opening,
      openingDate: now,
      now: now,
    );
  }

  test('migration 001 enforces foreign keys and survives reopen', () {
    final path = '${testRoot.path}/migration.db';
    testRoot.createSync(recursive: true);
    final file = File(path);
    if (file.existsSync()) file.deleteSync();
    var database = FinancialDatabase.open(path: path, key: key);
    seedLedger(database);
    expect(
      () => database.createAccount(
        id: 'orphan',
        ledgerId: 'missing',
        name: 'orphan',
        type: AccountType.cash,
        currency: 'GBP',
        openingBalanceMinor: 0,
        openingDate: DateTime.utc(2026),
        now: DateTime.utc(2026),
      ),
      throwsA(isA<Exception>()),
    );
    database.close();

    database = FinancialDatabase.open(path: path, key: key);
    expect(database.rowCount('ledger'), 1);
    expect(database.rowCount('account'), 1);
    database.close();
  });

  test('everyday read models survive reopen and support search', () {
    final path = '${testRoot.path}/everyday-read-model.db';
    testRoot.createSync(recursive: true);
    final file = File(path);
    if (file.existsSync()) file.deleteSync();
    var database = FinancialDatabase.open(path: path, key: key);
    final now = DateTime.now();
    seedLedger(database);
    database.createCategory(
      id: 'food',
      ledgerId: 'ledger-gbp',
      name: 'Food',
      type: EventKind.expense,
      now: now,
    );
    database.recordExpense(
      eventId: 'lunch',
      ledgerId: 'ledger-gbp',
      accountId: 'cash-gbp',
      amount: Money.parse('12.34', 'GBP'),
      occurredAt: now,
      localDate:
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
      timezone: timezone,
      splits: const <String, int>{'food': 1234},
    );
    database.close();

    database = FinancialDatabase.open(path: path, key: key);
    addTearDown(database.close);
    expect(database.listLedgers().single.baseCurrency, 'GBP');
    expect(database.listAccounts('ledger-gbp').single.balanceMinor, -1234);
    final matches = database.listTransactions(search: 'food');
    expect(matches.single.id, 'lunch');
    expect(matches.single.categoryName, 'Food');
    expect(database.listTransactions(search: 'missing'), isEmpty);
  });

  test('FIN-001 and FIN-007 expense, balance and exact splits', () {
    final database = openFresh('expense-splits');
    addTearDown(database.close);
    seedLedger(database);
    final now = DateTime.utc(2026, 1, 15, 12);
    database.createCategory(
      id: 'food',
      ledgerId: 'ledger-gbp',
      name: 'Food',
      type: EventKind.expense,
      now: now,
    );
    database.createCategory(
      id: 'travel',
      ledgerId: 'ledger-gbp',
      name: 'Travel',
      type: EventKind.expense,
      now: now,
    );
    database.recordExpense(
      eventId: 'expense-100',
      ledgerId: 'ledger-gbp',
      accountId: 'cash-gbp',
      amount: Money.parse('100', 'GBP'),
      occurredAt: now,
      localDate: '2026-01-15',
      timezone: timezone,
      splits: const <String, int>{'food': 3500, 'travel': 6500},
    );
    expect(database.accountBalanceMinor('cash-gbp'), -10000);
    final summary = database.summary(
      ledgerIds: const <String>['ledger-gbp'],
      start: DateTime.utc(2026, 1),
      end: DateTime.utc(2026, 2),
      currency: 'GBP',
    );
    expect(summary.grossExpenseMinor, 10000);
    expect(summary.ordinaryIncomeMinor, 0);
    expect(summary.netSurplusMinor, -10000);

    expect(
      () => database.recordExpense(
        eventId: 'invalid-split',
        ledgerId: 'ledger-gbp',
        accountId: 'cash-gbp',
        amount: Money.parse('10', 'GBP'),
        occurredAt: now,
        localDate: '2026-01-15',
        timezone: timezone,
        splits: const <String, int>{'food': 999},
      ),
      throwsStateError,
    );
    expect(database.rowCount('financial_event'), 1);
  });

  test('FIN-002 to FIN-004 cross-ledger transfer is atomic and bounded', () {
    final database = openFresh('transfer');
    addTearDown(database.close);
    seedLedger(database, opening: 20000);
    seedLedger(
      database,
      ledgerId: 'ledger-cny',
      accountId: 'cash-cny',
      currency: 'CNY',
    );
    final now = DateTime.utc(2026, 3, 5, 9);

    expect(
      () => database.createTransfer(
        groupId: 'bad-group',
        sourceEventId: 'bad-source',
        destinationEventId: 'bad-destination',
        sourceLedgerId: 'ledger-gbp',
        sourceAccountId: 'cash-gbp',
        sourceAmount: Money.parse('100', 'GBP'),
        destinationLedgerId: 'ledger-cny',
        destinationAccountId: 'missing',
        destinationAmount: Money.parse('930', 'CNY'),
        exactRate: '9.3',
        occurredAt: now,
        localDate: '2026-03-05',
        timezone: timezone,
      ),
      throwsStateError,
    );
    expect(database.rowCount('transfer_group'), 0);
    expect(database.rowCount('financial_event'), 0);

    database.createTransfer(
      groupId: 'transfer-group',
      sourceEventId: 'transfer-source',
      destinationEventId: 'transfer-destination',
      sourceLedgerId: 'ledger-gbp',
      sourceAccountId: 'cash-gbp',
      sourceAmount: Money.parse('100', 'GBP'),
      destinationLedgerId: 'ledger-cny',
      destinationAccountId: 'cash-cny',
      destinationAmount: Money.parse('930', 'CNY'),
      exactRate: '9.3',
      feeEventId: 'transfer-fee',
      fee: Money.parse('1', 'GBP'),
      occurredAt: now,
      localDate: '2026-03-05',
      timezone: timezone,
    );
    expect(database.accountBalanceMinor('cash-gbp'), 9900);
    expect(database.accountBalanceMinor('cash-cny'), 93000);

    final sourceOnly = database.summary(
      ledgerIds: const <String>['ledger-gbp'],
      start: DateTime.utc(2026, 3),
      end: DateTime.utc(2026, 4),
      currency: 'GBP',
    );
    expect(sourceOnly.ordinaryExpenseMinor, 100);
    expect(sourceOnly.ordinaryIncomeMinor, 0);
    expect(sourceOnly.boundaryOutflowByCurrency, <String, int>{'GBP': 10000});

    final destinationOnly = database.summary(
      ledgerIds: const <String>['ledger-cny'],
      start: DateTime.utc(2026, 3),
      end: DateTime.utc(2026, 4),
      currency: 'CNY',
    );
    expect(destinationOnly.ordinaryIncomeMinor, 0);
    expect(destinationOnly.boundaryInflowByCurrency, <String, int>{
      'CNY': 93000,
    });

    final global = database.summary(
      ledgerIds: const <String>['ledger-gbp', 'ledger-cny'],
      start: DateTime.utc(2026, 3),
      end: DateTime.utc(2026, 4),
      currency: 'GBP',
    );
    expect(global.boundaryInflowByCurrency, isEmpty);
    expect(global.boundaryOutflowByCurrency, isEmpty);
    expect(global.ordinaryExpenseMinor, 100);
  });

  test('FIN-005 credit purchase and repayment count expense once', () {
    final database = openFresh('credit-card');
    addTearDown(database.close);
    seedLedger(database, opening: 20000);
    database.createAccount(
      id: 'credit-card',
      ledgerId: 'ledger-gbp',
      name: 'Credit card',
      type: AccountType.credit,
      currency: 'GBP',
      openingBalanceMinor: 0,
      openingDate: DateTime.utc(2026, 1),
      now: DateTime.utc(2026, 1),
    );
    final purchase = DateTime.utc(2026, 4, 3);
    database.recordExpense(
      eventId: 'card-purchase',
      ledgerId: 'ledger-gbp',
      accountId: 'credit-card',
      amount: Money.parse('100', 'GBP'),
      occurredAt: purchase,
      localDate: '2026-04-03',
      timezone: timezone,
    );
    expect(database.accountBalanceMinor('credit-card'), 10000);
    database.recordCardRepayment(
      eventId: 'card-repayment',
      ledgerId: 'ledger-gbp',
      bankAccountId: 'cash-gbp',
      creditAccountId: 'credit-card',
      amount: Money.parse('100', 'GBP'),
      occurredAt: DateTime.utc(2026, 4, 20),
      localDate: '2026-04-20',
      timezone: timezone,
    );
    expect(database.accountBalanceMinor('cash-gbp'), 10000);
    expect(database.accountBalanceMinor('credit-card'), 0);
    final summary = database.summary(
      ledgerIds: const <String>['ledger-gbp'],
      start: DateTime.utc(2026, 4),
      end: DateTime.utc(2026, 5),
      currency: 'GBP',
    );
    expect(summary.ordinaryExpenseMinor, 10000);
  });

  test(
    'FIN-006 refund affects settlement period and cannot exceed original',
    () {
      final database = openFresh('refund');
      addTearDown(database.close);
      seedLedger(database);
      database.recordExpense(
        eventId: 'purchase',
        ledgerId: 'ledger-gbp',
        accountId: 'cash-gbp',
        amount: Money.parse('50', 'GBP'),
        occurredAt: DateTime.utc(2026, 1, 20),
        localDate: '2026-01-20',
        timezone: timezone,
      );
      database.recordRefund(
        eventId: 'refund-20',
        linkId: 'refund-link-20',
        originalExpenseId: 'purchase',
        accountId: 'cash-gbp',
        amount: Money.parse('20', 'GBP'),
        occurredAt: DateTime.utc(2026, 2, 2),
        localDate: '2026-02-02',
        timezone: timezone,
      );
      final january = database.summary(
        ledgerIds: const <String>['ledger-gbp'],
        start: DateTime.utc(2026, 1),
        end: DateTime.utc(2026, 2),
        currency: 'GBP',
      );
      final february = database.summary(
        ledgerIds: const <String>['ledger-gbp'],
        start: DateTime.utc(2026, 2),
        end: DateTime.utc(2026, 3),
        currency: 'GBP',
      );
      expect(january.ordinaryExpenseMinor, 5000);
      expect(february.refundMinor, 2000);
      expect(february.ordinaryExpenseMinor, -2000);
      expect(database.accountBalanceMinor('cash-gbp'), -3000);
      expect(
        () => database.recordRefund(
          eventId: 'refund-too-much',
          linkId: 'refund-link-too-much',
          originalExpenseId: 'purchase',
          accountId: 'cash-gbp',
          amount: Money.parse('31', 'GBP'),
          occurredAt: DateTime.utc(2026, 2, 3),
          localDate: '2026-02-03',
          timezone: timezone,
        ),
        throwsStateError,
      );
      expect(database.rowCount('refund_link'), 1);
    },
  );

  test('FIN-008 historical FX is append-only and enforces seven-day warning', () {
    final database = openFresh('fx');
    addTearDown(database.close);
    database.saveFxRate(
      id: 'rate-old',
      fromCurrency: 'GBP',
      toCurrency: 'CNY',
      exactRate: '9.1',
      effectiveAt: DateTime.utc(2026, 1, 1),
      retrievedAt: DateTime.utc(2026, 1, 1, 1),
      provider: 'fixture-primary',
      providerPriority: 0,
    );
    database.saveFxRate(
      id: 'rate-new',
      fromCurrency: 'GBP',
      toCurrency: 'CNY',
      exactRate: '9.3',
      effectiveAt: DateTime.utc(2026, 1, 10),
      retrievedAt: DateTime.utc(2026, 1, 10, 1),
      provider: 'fixture-primary',
      providerPriority: 0,
    );
    expect(
      database
          .selectHistoricalRate(
            fromCurrency: 'GBP',
            toCurrency: 'CNY',
            at: DateTime.utc(2026, 1, 5),
          )!
          .rate,
      '9.1',
    );
    final current = database.selectHistoricalRate(
      fromCurrency: 'GBP',
      toCurrency: 'CNY',
      at: DateTime.utc(2026, 1, 12),
    )!;
    expect(current.rate, '9.3');
    expect(current.isTooOld, isFalse);
    expect(
      database
          .selectHistoricalRate(
            fromCurrency: 'GBP',
            toCurrency: 'CNY',
            at: DateTime.utc(2026, 1, 20),
          )!
          .isTooOld,
      isTrue,
    );
    expect(database.rowCount('fx_rate'), 2);
    debugPrint(
      'Migration schema: ${FinancialDatabase.schemaVersion}; FIN core rows verified',
    );
  });

  test(
    'reimbursement, debt principal and reconciliation stay out of profit',
    () {
      final database = openFresh('debt-reconcile');
      addTearDown(database.close);
      seedLedger(database);
      database.createAccount(
        id: 'debt-account',
        ledgerId: 'ledger-gbp',
        name: 'Loan',
        type: AccountType.debt,
        currency: 'GBP',
        openingBalanceMinor: 0,
        openingDate: DateTime.utc(2026, 1),
        now: DateTime.utc(2026, 1),
      );
      database.recordDebtMovement(
        eventId: 'borrow',
        ledgerId: 'ledger-gbp',
        assetAccountId: 'cash-gbp',
        debtAccountId: 'debt-account',
        amount: Money.parse('1000', 'GBP'),
        borrowing: true,
        occurredAt: DateTime.utc(2026, 5, 1),
        localDate: '2026-05-01',
        timezone: timezone,
      );
      database.recordDebtMovement(
        eventId: 'repay',
        ledgerId: 'ledger-gbp',
        assetAccountId: 'cash-gbp',
        debtAccountId: 'debt-account',
        amount: Money.parse('400', 'GBP'),
        borrowing: false,
        occurredAt: DateTime.utc(2026, 5, 10),
        localDate: '2026-05-10',
        timezone: timezone,
      );
      expect(database.accountBalanceMinor('cash-gbp'), 60000);
      expect(database.accountBalanceMinor('debt-account'), 60000);

      database.recordExpense(
        eventId: 'work-expense',
        ledgerId: 'ledger-gbp',
        accountId: 'cash-gbp',
        amount: Money.parse('100', 'GBP'),
        occurredAt: DateTime.utc(2026, 5, 12),
        localDate: '2026-05-12',
        timezone: timezone,
      );
      database.recordReimbursement(
        eventId: 'work-reimbursement',
        linkId: 'work-reimbursement-link',
        originalExpenseId: 'work-expense',
        accountId: 'cash-gbp',
        amount: Money.parse('40', 'GBP'),
        occurredAt: DateTime.utc(2026, 5, 15),
        localDate: '2026-05-15',
        timezone: timezone,
      );
      expect(database.accountBalanceMinor('cash-gbp'), 54000);
      database.reconcileAccount(
        reconciliationId: 'reconcile-1',
        adjustmentEventId: 'adjustment-1',
        accountId: 'cash-gbp',
        statementBalance: Money.parse('550', 'GBP'),
        statementAt: DateTime.utc(2026, 5, 31),
        localDate: '2026-05-31',
        timezone: timezone,
      );
      expect(database.accountBalanceMinor('cash-gbp'), 55000);
      final summary = database.summary(
        ledgerIds: const <String>['ledger-gbp'],
        start: DateTime.utc(2026, 5),
        end: DateTime.utc(2026, 6),
        currency: 'GBP',
      );
      expect(summary.ordinaryIncomeMinor, 0);
      expect(summary.ordinaryExpenseMinor, 10000);
    },
  );

  test('minimal native JSON snapshot restores relations and balances', () {
    final source = openFresh('snapshot-source');
    seedLedger(source, opening: 1234);
    source.recordExpense(
      eventId: 'snapshot-expense',
      ledgerId: 'ledger-gbp',
      accountId: 'cash-gbp',
      amount: Money.parse('2.34', 'GBP'),
      occurredAt: DateTime.utc(2026, 6, 1),
      localDate: '2026-06-01',
      timezone: timezone,
    );
    final snapshot = source.exportSnapshotJson();
    final expectedBalance = source.accountBalanceMinor('cash-gbp');
    source.close();

    final restored = openFresh('snapshot-restored');
    addTearDown(restored.close);
    restored.restoreSnapshotJson(snapshot);
    expect(restored.rowCount('ledger'), 1);
    expect(restored.rowCount('account'), 1);
    expect(restored.rowCount('financial_event'), 1);
    expect(restored.rowCount('account_posting'), 1);
    expect(restored.accountBalanceMinor('cash-gbp'), expectedBalance);
    expect(() => restored.restoreSnapshotJson(snapshot), throwsStateError);
    expect(restored.rowCount('financial_event'), 1);
  });

  test(
    'deterministic operation sequence preserves posting balance invariant',
    () {
      final database = openFresh('balance-property');
      addTearDown(database.close);
      seedLedger(database, opening: 100000);
      var expected = 100000;
      for (var index = 0; index < 100; index++) {
        final amount = Money.fromMinor(index + 1, 'GBP');
        final occurredAt = DateTime.utc(
          2026,
          7,
          1,
        ).add(Duration(minutes: index));
        if (index.isEven) {
          database.recordExpense(
            eventId: 'property-expense-$index',
            ledgerId: 'ledger-gbp',
            accountId: 'cash-gbp',
            amount: amount,
            occurredAt: occurredAt,
            localDate: '2026-07-01',
            timezone: timezone,
          );
          expected -= amount.minorUnits;
        } else {
          database.recordIncome(
            eventId: 'property-income-$index',
            ledgerId: 'ledger-gbp',
            accountId: 'cash-gbp',
            amount: amount,
            occurredAt: occurredAt,
            localDate: '2026-07-01',
            timezone: timezone,
          );
          expected += amount.minorUnits;
        }
        expect(database.accountBalanceMinor('cash-gbp'), expected);
      }
      expect(database.rowCount('financial_event'), 100);
      expect(database.rowCount('account_posting'), 100);
    },
  );
}
