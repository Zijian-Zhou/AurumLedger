enum AccountType { cash, bank, debit, credit, eWallet, storedValue, debt }

extension AccountTypeStorage on AccountType {
  String get value => switch (this) {
    AccountType.eWallet => 'e_wallet',
    AccountType.storedValue => 'stored_value',
    _ => name,
  };

  bool get isLiability =>
      this == AccountType.credit || this == AccountType.debt;
}

enum EventKind {
  expense,
  income,
  transferOut,
  transferIn,
  transferFee,
  refund,
  reimbursement,
  cardRepayment,
  debtBorrowing,
  debtRepayment,
  adjustment,
  reversal,
}

extension EventKindStorage on EventKind {
  String get value => switch (this) {
    EventKind.transferOut => 'transfer_out',
    EventKind.transferIn => 'transfer_in',
    EventKind.transferFee => 'transfer_fee',
    EventKind.cardRepayment => 'card_repayment',
    EventKind.debtBorrowing => 'debt_borrowing',
    EventKind.debtRepayment => 'debt_repayment',
    _ => name,
  };
}

class FinancialSummary {
  const FinancialSummary({
    required this.ordinaryIncomeMinor,
    required this.grossExpenseMinor,
    required this.refundMinor,
    required this.ordinaryExpenseMinor,
    required this.boundaryInflowByCurrency,
    required this.boundaryOutflowByCurrency,
  });

  final int ordinaryIncomeMinor;
  final int grossExpenseMinor;
  final int refundMinor;
  final int ordinaryExpenseMinor;
  final Map<String, int> boundaryInflowByCurrency;
  final Map<String, int> boundaryOutflowByCurrency;

  int get netSurplusMinor => ordinaryIncomeMinor - ordinaryExpenseMinor;
}

class HistoricalRateSelection {
  const HistoricalRateSelection({required this.rate, required this.isTooOld});

  final String rate;
  final bool isTooOld;
}

class LedgerView {
  const LedgerView({
    required this.id,
    required this.name,
    required this.baseCurrency,
    this.extraCurrencies = const <String>[],
  });

  final String id;
  final String name;
  final String baseCurrency;

  /// Secondary currencies offered when recording; never the base.
  final List<String> extraCurrencies;

  bool get isMultiCurrency => extraCurrencies.isNotEmpty;

  List<String> get currencies => <String>[baseCurrency, ...extraCurrencies];
}

class AccountView {
  const AccountView({
    required this.id,
    required this.ledgerId,
    required this.name,
    required this.type,
    required this.currency,
    required this.balanceMinor,
    this.extraCurrencies = const <String>[],
    this.balances = const <String, int>{},
  });

  final String id;
  final String ledgerId;
  final String name;
  final AccountType type;

  /// Main currency: the default for new entries and the account's total.
  final String currency;

  /// Balance held in [currency].
  final int balanceMinor;

  /// Other currencies the account holds; never the main one.
  final List<String> extraCurrencies;

  /// Balance per currency for every currency with a balance or listed in
  /// [currencies], main currency first.
  final Map<String, int> balances;

  bool get isMultiCurrency => extraCurrencies.isNotEmpty;

  List<String> get currencies => <String>[currency, ...extraCurrencies];

  bool holds(String code) => code == currency || extraCurrencies.contains(code);

  /// Balance in [code], zero when none.
  int balanceIn(String code) =>
      code == currency ? balanceMinor : (balances[code] ?? 0);
}

class CategoryView {
  const CategoryView({
    required this.id,
    required this.ledgerId,
    required this.name,
    required this.kind,
    this.icon,
    this.color,
    this.parentId,
  });

  final String id;
  final String ledgerId;
  final String name;
  final EventKind kind;
  final String? icon;
  final int? color;

  /// Set for second-level categories.
  final String? parentId;
}

class TransactionView {
  const TransactionView({
    required this.id,
    required this.ledgerId,
    required this.kind,
    required this.amountMinor,
    required this.currency,
    required this.occurredAt,
    required this.accountName,
    required this.categoryName,
  });

  final String id;
  final String ledgerId;
  final EventKind kind;
  final int amountMinor;
  final String currency;
  final DateTime occurredAt;
  final String accountName;
  final String? categoryName;
}

/// One user-visible row in a transaction list. A transfer is presented as a
/// single row (its outgoing leg) carrying the counter account and fee.
class EntryView {
  const EntryView({
    required this.id,
    required this.ledgerId,
    required this.kind,
    required this.amountMinor,
    required this.currency,
    required this.occurredAt,
    required this.localDate,
    required this.revision,
    this.note,
    this.accountId,
    this.accountName,
    this.categoryId,
    this.categoryName,
    this.categoryIcon,
    this.categoryColor,
    this.splitCount = 0,
    this.transferGroupId,
    this.counterAccountId,
    this.counterAccountName,
    this.counterAmountMinor,
    this.counterCurrency,
    this.feeMinor,
    this.baseAmountMinor,
    this.enteredAmountMinor,
    this.enteredCurrency,
    this.fxRate,
    this.fxPending = false,
    this.parentCategoryName,
  });

  final String id;
  final String ledgerId;
  final EventKind kind;
  final int amountMinor;
  final String currency;
  final DateTime occurredAt;
  final String localDate;
  final int revision;
  final String? note;
  final String? accountId;
  final String? accountName;
  final String? categoryId;
  final String? categoryName;
  final String? categoryIcon;
  final int? categoryColor;
  final int splitCount;
  final String? transferGroupId;
  final String? counterAccountId;
  final String? counterAccountName;
  final int? counterAmountMinor;
  final String? counterCurrency;
  final int? feeMinor;

  /// Amount in the ledger's base currency (null until converted).
  final int? baseAmountMinor;

  /// Amount as typed when recorded in a currency other than the account's.
  final int? enteredAmountMinor;
  final String? enteredCurrency;

  /// Rate applied: 1 [enteredCurrency] = [fxRate] [currency].
  final String? fxRate;

  /// Converted with the last known rate while offline; recomputed later.
  final bool fxPending;
  final String? parentCategoryName;

  bool get isTransfer =>
      kind == EventKind.transferOut || kind == EventKind.transferIn;

  /// +1 money in, -1 money out, 0 neutral movement between own accounts.
  int get direction => switch (kind) {
    EventKind.income || EventKind.refund || EventKind.reimbursement => 1,
    EventKind.expense || EventKind.transferFee => -1,
    _ => 0,
  };

  /// Money moving between the user's own accounts (net worth unchanged).
  bool get isMovement =>
      isTransfer ||
      kind == EventKind.cardRepayment ||
      kind == EventKind.debtRepayment ||
      kind == EventKind.debtBorrowing;

  /// (from, to) account names for movements.
  (String?, String?) get movementEnds => switch (kind) {
    EventKind.transferIn ||
    EventKind.debtBorrowing => (counterAccountName, accountName),
    _ => (accountName, counterAccountName),
  };

  bool get isEditable =>
      kind == EventKind.expense ||
      kind == EventKind.income ||
      kind == EventKind.transferOut ||
      kind == EventKind.transferIn;
}

/// Ordinary income/expense for one local calendar day in one currency.
/// Expense includes transfer fees and is net of refunds (policy A1).
class DailyTotal {
  const DailyTotal({
    required this.localDate,
    required this.incomeMinor,
    required this.expenseMinor,
    required this.count,
  });

  final String localDate;
  final int incomeMinor;
  final int expenseMinor;
  final int count;

  int get netMinor => incomeMinor - expenseMinor;
}

class PeriodTotals {
  const PeriodTotals({
    required this.incomeMinor,
    required this.expenseMinor,
    required this.count,
    required this.otherCurrencyCount,
  });

  static const zero = PeriodTotals(
    incomeMinor: 0,
    expenseMinor: 0,
    count: 0,
    otherCurrencyCount: 0,
  );

  final int incomeMinor;
  final int expenseMinor;
  final int count;

  /// Ordinary events excluded because they are not in the report currency.
  final int otherCurrencyCount;

  int get netMinor => incomeMinor - expenseMinor;
}

/// Income/expense of one currency as typed (home card "by currency").
class CurrencyTotal {
  const CurrencyTotal({
    required this.currency,
    required this.incomeMinor,
    required this.expenseMinor,
    required this.count,
  });

  final String currency;
  final int incomeMinor;
  final int expenseMinor;
  final int count;
}

class StoredFxRate {
  const StoredFxRate({
    required this.rate,
    required this.effectiveDate,
    required this.retrievedAt,
    required this.provider,
  });

  /// 1 from = [rate] to, as an exact decimal string.
  final String rate;
  final String effectiveDate;
  final DateTime retrievedAt;
  final String provider;
}

/// An event whose base amount or provisional rate still needs work.
class FxWorkItem {
  const FxWorkItem({
    required this.eventId,
    required this.kind,
    required this.amountMinor,
    required this.currency,
    required this.localDate,
    required this.baseCurrency,
    required this.pending,
    this.enteredMinor,
    this.enteredCurrency,
    this.rate,
    this.baseMinor,
  });

  final String eventId;
  final EventKind kind;
  final int amountMinor;
  final String currency;
  final String localDate;
  final String baseCurrency;
  final bool pending;
  final int? enteredMinor;
  final String? enteredCurrency;
  final String? rate;
  final int? baseMinor;
}

class CategoryTotal {
  const CategoryTotal({
    required this.categoryId,
    required this.name,
    required this.totalMinor,
    required this.count,
    this.icon,
    this.color,
  });

  /// Synthetic id for transfer fees, which are expenses without a category.
  static const transferFeesId = '__transfer_fees__';

  final String categoryId;
  final String name;
  final String? icon;
  final int? color;
  final int totalMinor;
  final int count;
}

class ImportBatchView {
  const ImportBatchView({
    required this.id,
    required this.fileName,
    required this.format,
    required this.rowCount,
    required this.importedCount,
    required this.skippedCount,
    required this.createdAt,
    required this.undoneAt,
  });

  final String id;
  final String fileName;
  final String format;
  final int rowCount;
  final int importedCount;
  final int skippedCount;
  final DateTime createdAt;
  final DateTime? undoneAt;
}

/// An imported entry was edited or linked after import, so undoing the batch
/// would discard a later user change.
class ImportUndoConflict implements Exception {
  const ImportUndoConflict();

  @override
  String toString() => 'ImportUndoConflict: entries changed after import';
}
