import 'dart:math';

import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/data/book_store.dart';
import 'package:accounting_app/shared/dates.dart';

/// Seeds a clearly fictional demo ledger for the browser preview. Never offered
/// on Android, where the database may hold real data.
String seedSampleData(BookStore store, {required bool chinese}) {
  final today = Dates.dateOnly(store.now());
  final db = store.database;
  final ledgerId = store.createLedger(
    name: chinese ? '示例账本' : 'Sample ledger',
    currency: 'GBP',
    chinese: chinese,
    accountName: chinese ? '工资卡' : 'Current account',
    openingBalanceMinor: 320000,
  );
  final bank = db.listAccounts(ledgerId).single.id;
  final cash = store.createAccount(
    ledgerId: ledgerId,
    name: chinese ? '现金' : 'Cash',
    type: AccountType.cash,
    currency: 'GBP',
    openingBalanceMinor: 12000,
  );
  final card = store.createAccount(
    ledgerId: ledgerId,
    name: chinese ? '信用卡' : 'Credit card',
    type: AccountType.credit,
    currency: 'GBP',
  );
  store.createAccount(
    ledgerId: ledgerId,
    name: chinese ? '储蓄' : 'Savings',
    type: AccountType.bank,
    currency: 'GBP',
    openingBalanceMinor: 1250000,
  );
  // A multi-currency account: each currency keeps its own balance.
  final wise = store.createAccount(
    ledgerId: ledgerId,
    name: 'Wise',
    type: AccountType.bank,
    currency: 'GBP',
    extraCurrencies: const <String>['CNY', 'USD'],
    openingBalanceMinor: 45000,
  );

  String category(EventKind kind, String icon) =>
      db.listCategories(ledgerId, kind).firstWhere((c) => c.icon == icon).id;

  final random = Random(42);
  void spend(
    DateTime day,
    String icon,
    int minor,
    String account, [
    String? note,
  ]) {
    store.addEntry(
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: minor,
        accountId: account,
        date: day,
        categoryId: category(EventKind.expense, icon),
        note: note,
      ),
    );
  }

  for (var back = 80; back >= 0; back--) {
    final day = today.subtract(Duration(days: back));
    if (random.nextDouble() < 0.8) {
      spend(
        day,
        'food',
        600 + random.nextInt(2400),
        card,
        random.nextBool() ? (chinese ? '午餐' : 'Lunch') : null,
      );
    }
    if (random.nextDouble() < 0.35) {
      spend(day, 'groceries', 1500 + random.nextInt(4500), bank);
    }
    if (random.nextDouble() < 0.5) {
      spend(
        day,
        'transport',
        250 + random.nextInt(900),
        random.nextDouble() < 0.4 ? cash : card,
      );
    }
    if (random.nextDouble() < 0.12) {
      spend(day, 'shopping', 2000 + random.nextInt(9000), card);
    }
    if (random.nextDouble() < 0.08) {
      spend(
        day,
        'entertainment',
        1200 + random.nextInt(3000),
        card,
        chinese ? '电影' : 'Cinema',
      );
    }
    if (day.day == 1) {
      spend(day, 'housing', 135000, bank, chinese ? '房租' : 'Rent');
      spend(day, 'subscription', 1099, card, 'Music');
    }
    if (day.day == 5) spend(day, 'utilities', 8650, bank);
    if (day.day == 25) {
      store.addEntry(
        EntryDraft(
          kind: EventKind.income,
          amountMinor: 385000,
          accountId: bank,
          date: day,
          categoryId: category(EventKind.income, 'salary'),
          note: chinese ? '月薪' : 'Monthly pay',
        ),
      );
    }
    if (day.day == 28) {
      store.addEntry(
        EntryDraft(
          kind: EventKind.transferOut,
          amountMinor: 60000,
          accountId: bank,
          toAccountId: card,
          date: day,
          note: chinese ? '还信用卡' : 'Card payment',
        ),
      );
    }
    if (day.day == 10 || day.day == 24) {
      store.addEntry(
        EntryDraft(
          kind: EventKind.transferOut,
          amountMinor: 10000,
          accountId: bank,
          toAccountId: cash,
          feeMinor: 150,
          date: day,
          note: chinese ? 'ATM 取现' : 'ATM withdrawal',
        ),
      );
    }
  }
  store
    ..addEntry(
      EntryDraft(
        kind: EventKind.income,
        amountMinor: 298000,
        currency: 'CNY',
        accountId: wise,
        date: today.subtract(const Duration(days: 12)),
        categoryId: category(EventKind.income, 'sidejob'),
        note: chinese ? '稿费' : 'Freelance',
      ),
    )
    ..addEntry(
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: 6800,
        currency: 'CNY',
        accountId: wise,
        date: today.subtract(const Duration(days: 2)),
        categoryId: category(EventKind.expense, 'food'),
        note: chinese ? '火锅' : 'Hotpot',
      ),
    );
  return ledgerId;
}
