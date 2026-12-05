import 'dart:convert';
import 'dart:typed_data';

import 'package:accounting_app/core/database/native_connection.dart';
import 'package:accounting_app/core/money/exact_money.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:sqlite3/common.dart';

export 'package:accounting_app/core/domain/bookkeeping_models.dart';

class FinancialDatabase {
  FinancialDatabase._(this._database);

  static const schemaVersion = 5;
  final CommonDatabase _database;
  int _transactionDepth = 0;

  /// Opens an SQLCipher database file on native platforms.
  static FinancialDatabase open({
    required String path,
    required Uint8List key,
  }) {
    if (key.length != 32) {
      throw ArgumentError.value(key.length, 'key.length', 'must be 32 bytes');
    }
    return fromConnection(openNativeConnection(path), key: key);
  }

  /// Wraps an already-open connection (native or WebAssembly), applying the
  /// SQLCipher key when supplied and running pending migrations.
  static FinancialDatabase fromConnection(
    CommonDatabase database, {
    Uint8List? key,
  }) {
    try {
      if (key != null) {
        database.execute("PRAGMA key = \"x'${_hex(key)}'\"");
      }
      database.execute('PRAGMA foreign_keys = ON');
      final currentVersion = database.userVersion;
      if (currentVersion > schemaVersion) {
        throw StateError(
          'Database schema $currentVersion is newer than supported $schemaVersion',
        );
      }
      _migrate(database, from: currentVersion);
      return FinancialDatabase._(database);
    } catch (_) {
      database.close();
      rethrow;
    }
  }

  void close() => _database.close();

  void createLedger({
    required String id,
    required String name,
    required String baseCurrency,
    required DateTime now,
    List<String> extraCurrencies = const <String>[],
  }) {
    final base = CurrencyExponent.normalizeCurrency(baseCurrency);
    _database.execute(
      'INSERT INTO ledger(id,name,base_currency,extra_currencies,created_at,updated_at) VALUES(?,?,?,?,?,?)',
      <Object?>[
        id,
        name,
        base,
        _currencyList(base, extraCurrencies),
        _utc(now),
        _utc(now),
      ],
    );
  }

  /// Sets the secondary currencies a ledger offers when recording. Amounts
  /// are always reported in the base currency.
  void setLedgerCurrencies(
    String ledgerId,
    List<String> extraCurrencies, {
    required DateTime now,
  }) {
    final base =
        _database.select(
              'SELECT base_currency FROM ledger WHERE id=?',
              <Object?>[ledgerId],
            ).single['base_currency']!
            as String;
    _database.execute(
      'UPDATE ledger SET extra_currencies=?,revision=revision+1,updated_at=? WHERE id=?',
      <Object?>[_currencyList(base, extraCurrencies), _utc(now), ledgerId],
    );
  }

  /// Changes a ledger's reporting currency. Base amounts are reset: entries
  /// already in (or typed in) the new currency take that amount; all others
  /// are converted again by the FX service at their own dates.
  void setLedgerBaseCurrency(
    String ledgerId,
    String baseCurrency, {
    required List<String> extraCurrencies,
    required DateTime now,
  }) {
    final base = CurrencyExponent.normalizeCurrency(baseCurrency);
    _inTransaction(() {
      _database.execute(
        'UPDATE ledger SET base_currency=?,extra_currencies=?,revision=revision+1,updated_at=? WHERE id=?',
        <Object?>[
          base,
          _currencyList(base, extraCurrencies),
          _utc(now),
          ledgerId,
        ],
      );
      _database.execute(
        'UPDATE financial_event SET base_amount_minor=CASE WHEN currency=? THEN amount_minor WHEN entered_currency=? THEN entered_amount_minor ELSE NULL END WHERE ledger_id=?',
        <Object?>[base, base, ledgerId],
      );
    });
  }

  static String _currencyList(String base, List<String> codes) => <String>{
    for (final code in codes) CurrencyExponent.normalizeCurrency(code),
  }.where((code) => code != base).join(',');

  void createAccount({
    required String id,
    required String ledgerId,
    required String name,
    required AccountType type,
    required String currency,
    required int openingBalanceMinor,
    required DateTime openingDate,
    required DateTime now,
    List<String> extraCurrencies = const <String>[],
  }) {
    Money.fromMinor(openingBalanceMinor, currency);
    final main = CurrencyExponent.normalizeCurrency(currency);
    _database.execute(
      'INSERT INTO account(id,ledger_id,name,type,currency,extra_currencies,opening_balance_minor,opening_date,created_at,updated_at) VALUES(?,?,?,?,?,?,?,?,?,?)',
      <Object?>[
        id,
        ledgerId,
        name,
        type.value,
        main,
        _currencyList(main, extraCurrencies),
        openingBalanceMinor,
        _utc(openingDate),
        _utc(now),
        _utc(now),
      ],
    );
  }

  void createCategory({
    required String id,
    required String ledgerId,
    required String name,
    required EventKind type,
    String? parentId,
    String? icon,
    int? color,
    int sortOrder = 0,
    required DateTime now,
  }) {
    if (type != EventKind.expense && type != EventKind.income) {
      throw ArgumentError.value(type, 'type', 'must be expense or income');
    }
    if (parentId != null) {
      final parent = _database.select(
        'SELECT ledger_id,type,parent_id FROM category WHERE id=?',
        <Object?>[parentId],
      );
      if (parent.isEmpty ||
          parent.single['ledger_id'] != ledgerId ||
          parent.single['type'] != type.value ||
          parent.single['parent_id'] != null) {
        throw StateError('Invalid category parent');
      }
    }
    _database.execute(
      'INSERT INTO category(id,ledger_id,parent_id,type,name,icon,color,sort_order,created_at,updated_at) VALUES(?,?,?,?,?,?,?,?,?,?)',
      <Object?>[
        id,
        ledgerId,
        parentId,
        type.value,
        name,
        icon,
        color,
        sortOrder,
        _utc(now),
        _utc(now),
      ],
    );
  }

  void createTag({
    required String id,
    required String name,
    String? ledgerId,
    required DateTime now,
  }) {
    _database.execute(
      'INSERT INTO tag(id,owner_scope,ledger_id,name,created_at,updated_at) VALUES(?,?,?,?,?,?)',
      <Object?>[
        id,
        ledgerId == null ? 'global' : 'ledger',
        ledgerId,
        name,
        _utc(now),
        _utc(now),
      ],
    );
  }

  void recordExpense({
    required String eventId,
    required String ledgerId,
    required String accountId,
    required Money amount,
    required DateTime occurredAt,
    required String localDate,
    required String timezone,
    Map<String, int> splits = const <String, int>{},
    List<String> tagIds = const <String>[],
    String? note,
  }) {
    _recordClassified(
      eventId: eventId,
      ledgerId: ledgerId,
      accountId: accountId,
      amount: amount,
      kind: EventKind.expense,
      occurredAt: occurredAt,
      localDate: localDate,
      timezone: timezone,
      splits: splits,
      tagIds: tagIds,
      note: note,
    );
  }

  void recordIncome({
    required String eventId,
    required String ledgerId,
    required String accountId,
    required Money amount,
    required DateTime occurredAt,
    required String localDate,
    required String timezone,
    Map<String, int> splits = const <String, int>{},
    String? note,
  }) {
    _recordClassified(
      eventId: eventId,
      ledgerId: ledgerId,
      accountId: accountId,
      amount: amount,
      kind: EventKind.income,
      occurredAt: occurredAt,
      localDate: localDate,
      timezone: timezone,
      splits: splits,
      tagIds: const <String>[],
      note: note,
    );
  }

  void createTransfer({
    required String groupId,
    required String sourceEventId,
    required String destinationEventId,
    required String sourceLedgerId,
    required String sourceAccountId,
    required Money sourceAmount,
    required String destinationLedgerId,
    required String destinationAccountId,
    required Money destinationAmount,
    required String exactRate,
    required DateTime occurredAt,
    required String localDate,
    required String timezone,
    String? feeEventId,
    Money? fee,
    String? note,
  }) {
    _requirePositive(sourceAmount);
    _requirePositive(destinationAmount);
    if ((fee == null) != (feeEventId == null)) {
      throw ArgumentError('fee and feeEventId must be supplied together');
    }
    if (fee != null) {
      _requirePositive(fee);
      if (fee.currency != sourceAmount.currency) {
        throw ArgumentError('Transfer fee must use source account currency');
      }
    }
    final rate = ExactDecimal.parse(exactRate);
    if (rate.coefficient <= BigInt.zero) {
      throw ArgumentError.value(exactRate, 'exactRate', 'must be positive');
    }

    _inTransaction(() {
      _requireAccount(sourceAccountId, sourceLedgerId, sourceAmount.currency);
      _requireAccount(
        destinationAccountId,
        destinationLedgerId,
        destinationAmount.currency,
      );
      _database.execute(
        'INSERT INTO transfer_group(id,source_ledger_id,source_account_id,destination_ledger_id,destination_account_id,source_amount_minor,source_currency,destination_amount_minor,destination_currency,exact_rate,occurred_at,status) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)',
        <Object?>[
          groupId,
          sourceLedgerId,
          sourceAccountId,
          destinationLedgerId,
          destinationAccountId,
          sourceAmount.minorUnits,
          sourceAmount.currency,
          destinationAmount.minorUnits,
          destinationAmount.currency,
          rate.toString(),
          _utc(occurredAt),
          'active',
        ],
      );
      _insertEvent(
        id: sourceEventId,
        ledgerId: sourceLedgerId,
        kind: EventKind.transferOut,
        amount: sourceAmount,
        occurredAt: occurredAt,
        localDate: localDate,
        timezone: timezone,
        transferGroupId: groupId,
        note: note,
      );
      _insertPosting(
        id: '$sourceEventId:source',
        eventId: sourceEventId,
        accountId: sourceAccountId,
        ledgerId: sourceLedgerId,
        money: Money.fromMinor(-sourceAmount.minorUnits, sourceAmount.currency),
        role: 'transfer_source',
      );
      _insertEvent(
        id: destinationEventId,
        ledgerId: destinationLedgerId,
        kind: EventKind.transferIn,
        amount: destinationAmount,
        occurredAt: occurredAt,
        localDate: localDate,
        timezone: timezone,
        transferGroupId: groupId,
        note: note,
      );
      _insertPosting(
        id: '$destinationEventId:destination',
        eventId: destinationEventId,
        accountId: destinationAccountId,
        ledgerId: destinationLedgerId,
        money: destinationAmount,
        role: 'transfer_destination',
      );
      if (fee != null && feeEventId != null) {
        _insertEvent(
          id: feeEventId,
          ledgerId: sourceLedgerId,
          kind: EventKind.transferFee,
          amount: fee,
          occurredAt: occurredAt,
          localDate: localDate,
          timezone: timezone,
          transferGroupId: groupId,
        );
        _insertPosting(
          id: '$feeEventId:fee',
          eventId: feeEventId,
          accountId: sourceAccountId,
          ledgerId: sourceLedgerId,
          money: Money.fromMinor(-fee.minorUnits, fee.currency),
          role: 'fee',
        );
      }
    });
  }

  void recordRefund({
    required String eventId,
    required String linkId,
    required String originalExpenseId,
    required String accountId,
    required Money amount,
    required DateTime occurredAt,
    required String localDate,
    required String timezone,
  }) {
    _requirePositive(amount);
    _inTransaction(() {
      final originalRows = _database.select(
        'SELECT ledger_id,amount_minor,currency,kind FROM financial_event WHERE id=? AND deleted_at IS NULL',
        <Object?>[originalExpenseId],
      );
      if (originalRows.isEmpty || originalRows.single['kind'] != 'expense') {
        throw StateError('Refund original must be an active expense');
      }
      final original = originalRows.single;
      if (original['currency'] != amount.currency) {
        throw ArgumentError('Refund currency must match original expense');
      }
      final alreadyRefunded =
          _database.select(
                'SELECT COALESCE(SUM(l.amount_minor),0) AS total FROM refund_link l JOIN financial_event e ON e.id=l.refund_event_id AND e.deleted_at IS NULL WHERE l.original_event_id=?',
                <Object?>[originalExpenseId],
              ).single['total']!
              as int;
      final originalAmount = original['amount_minor']! as int;
      if (alreadyRefunded + amount.minorUnits > originalAmount) {
        throw StateError('Cumulative refund exceeds original expense');
      }
      final ledgerId = original['ledger_id']! as String;
      final account = _requireAccount(accountId, ledgerId, amount.currency);
      _insertEvent(
        id: eventId,
        ledgerId: ledgerId,
        kind: EventKind.refund,
        amount: amount,
        occurredAt: occurredAt,
        localDate: localDate,
        timezone: timezone,
      );
      final delta = account.type.isLiability
          ? -amount.minorUnits
          : amount.minorUnits;
      _insertPosting(
        id: '$eventId:refund',
        eventId: eventId,
        accountId: accountId,
        ledgerId: ledgerId,
        money: Money.fromMinor(delta, amount.currency),
        role: 'refund',
      );
      _database.execute(
        'INSERT INTO refund_link(id,original_event_id,refund_event_id,amount_minor,created_at) VALUES(?,?,?,?,?)',
        <Object?>[
          linkId,
          originalExpenseId,
          eventId,
          amount.minorUnits,
          _utc(occurredAt),
        ],
      );
    });
  }

  void recordCardRepayment({
    required String eventId,
    required String ledgerId,
    required String bankAccountId,
    required String creditAccountId,
    required Money amount,
    required DateTime occurredAt,
    required String localDate,
    required String timezone,
  }) {
    _requirePositive(amount);
    _inTransaction(() {
      final bank = _requireAccount(bankAccountId, ledgerId, amount.currency);
      final credit = _requireAccount(
        creditAccountId,
        ledgerId,
        amount.currency,
      );
      if (bank.type.isLiability || credit.type != AccountType.credit) {
        throw StateError(
          'Card repayment requires an asset source and credit card',
        );
      }
      _insertEvent(
        id: eventId,
        ledgerId: ledgerId,
        kind: EventKind.cardRepayment,
        amount: amount,
        occurredAt: occurredAt,
        localDate: localDate,
        timezone: timezone,
      );
      _insertPosting(
        id: '$eventId:bank',
        eventId: eventId,
        accountId: bankAccountId,
        ledgerId: ledgerId,
        money: Money.fromMinor(-amount.minorUnits, amount.currency),
        role: 'repayment_source',
      );
      _insertPosting(
        id: '$eventId:credit',
        eventId: eventId,
        accountId: creditAccountId,
        ledgerId: ledgerId,
        money: Money.fromMinor(-amount.minorUnits, amount.currency),
        role: 'repayment_liability',
      );
    });
  }

  void recordReimbursement({
    required String eventId,
    required String linkId,
    required String originalExpenseId,
    required String accountId,
    required Money amount,
    required DateTime occurredAt,
    required String localDate,
    required String timezone,
  }) {
    _requirePositive(amount);
    _inTransaction(() {
      final originals = _database.select(
        'SELECT ledger_id,amount_minor,currency,kind FROM financial_event WHERE id=? AND deleted_at IS NULL',
        <Object?>[originalExpenseId],
      );
      if (originals.isEmpty || originals.single['kind'] != 'expense') {
        throw StateError('Reimbursement original must be an active expense');
      }
      final original = originals.single;
      if (original['currency'] != amount.currency) {
        throw ArgumentError(
          'Reimbursement currency must match original expense',
        );
      }
      final alreadyReimbursed =
          _database.select(
                'SELECT COALESCE(SUM(l.amount_minor),0) AS total FROM reimbursement_link l JOIN financial_event e ON e.id=l.reimbursement_event_id AND e.deleted_at IS NULL WHERE l.original_event_id=?',
                <Object?>[originalExpenseId],
              ).single['total']!
              as int;
      final originalAmount = original['amount_minor']! as int;
      if (alreadyReimbursed + amount.minorUnits > originalAmount) {
        throw StateError('Cumulative reimbursement exceeds original expense');
      }
      final ledgerId = original['ledger_id']! as String;
      final account = _requireAccount(accountId, ledgerId, amount.currency);
      _insertEvent(
        id: eventId,
        ledgerId: ledgerId,
        kind: EventKind.reimbursement,
        amount: amount,
        occurredAt: occurredAt,
        localDate: localDate,
        timezone: timezone,
      );
      final delta = account.type.isLiability
          ? -amount.minorUnits
          : amount.minorUnits;
      _insertPosting(
        id: '$eventId:reimbursement',
        eventId: eventId,
        accountId: accountId,
        ledgerId: ledgerId,
        money: Money.fromMinor(delta, amount.currency),
        role: 'reimbursement',
      );
      _database.execute(
        'INSERT INTO reimbursement_link(id,original_event_id,reimbursement_event_id,amount_minor,created_at) VALUES(?,?,?,?,?)',
        <Object?>[
          linkId,
          originalExpenseId,
          eventId,
          amount.minorUnits,
          _utc(occurredAt),
        ],
      );
    });
  }

  void recordDebtMovement({
    required String eventId,
    required String ledgerId,
    required String assetAccountId,
    required String debtAccountId,
    required Money amount,
    required bool borrowing,
    required DateTime occurredAt,
    required String localDate,
    required String timezone,
  }) {
    _requirePositive(amount);
    _inTransaction(() {
      final asset = _requireAccount(assetAccountId, ledgerId, amount.currency);
      final debt = _requireAccount(debtAccountId, ledgerId, amount.currency);
      if (asset.type.isLiability || debt.type != AccountType.debt) {
        throw StateError('Debt movement requires an asset and debt account');
      }
      final kind = borrowing
          ? EventKind.debtBorrowing
          : EventKind.debtRepayment;
      _insertEvent(
        id: eventId,
        ledgerId: ledgerId,
        kind: kind,
        amount: amount,
        occurredAt: occurredAt,
        localDate: localDate,
        timezone: timezone,
      );
      final direction = borrowing ? 1 : -1;
      _insertPosting(
        id: '$eventId:asset',
        eventId: eventId,
        accountId: assetAccountId,
        ledgerId: ledgerId,
        money: Money.fromMinor(amount.minorUnits * direction, amount.currency),
        role: borrowing ? 'borrowed_cash' : 'principal_repayment_source',
      );
      _insertPosting(
        id: '$eventId:debt',
        eventId: eventId,
        accountId: debtAccountId,
        ledgerId: ledgerId,
        money: Money.fromMinor(amount.minorUnits * direction, amount.currency),
        role: borrowing ? 'debt_principal' : 'principal_repayment_liability',
      );
    });
  }

  void reconcileAccount({
    required String reconciliationId,
    required String adjustmentEventId,
    required String accountId,
    required Money statementBalance,
    required DateTime statementAt,
    required String localDate,
    required String timezone,
  }) {
    _inTransaction(() {
      final accountRows = _database.select(
        'SELECT ledger_id,currency,extra_currencies FROM account WHERE id=? AND archived=0',
        <Object?>[accountId],
      );
      if (accountRows.isEmpty ||
          !_accountHolds(accountRows.single, statementBalance.currency)) {
        throw StateError('Reconciliation account/currency mismatch');
      }
      final before = accountBalanceMinor(
        accountId,
        currency: statementBalance.currency,
      );
      final variance = statementBalance.minorUnits - before;
      final ledgerId = accountRows.single['ledger_id']! as String;
      if (variance != 0) {
        final absolute = Money.fromMinor(
          variance.abs(),
          statementBalance.currency,
        );
        _insertEvent(
          id: adjustmentEventId,
          ledgerId: ledgerId,
          kind: EventKind.adjustment,
          amount: absolute,
          occurredAt: statementAt,
          localDate: localDate,
          timezone: timezone,
        );
        _insertPosting(
          id: '$adjustmentEventId:adjustment',
          eventId: adjustmentEventId,
          accountId: accountId,
          ledgerId: ledgerId,
          money: Money.fromMinor(variance, statementBalance.currency),
          role: 'reconciliation_adjustment',
        );
      }
      _database.execute(
        'INSERT INTO reconciliation(id,account_id,statement_balance_minor,statement_at,computed_before_minor,variance_minor,adjustment_event_id,created_at) VALUES(?,?,?,?,?,?,?,?)',
        <Object?>[
          reconciliationId,
          accountId,
          statementBalance.minorUnits,
          _utc(statementAt),
          before,
          variance,
          variance == 0 ? null : adjustmentEventId,
          _utc(statementAt),
        ],
      );
    });
  }

  /// Balance in [currency], the account's main currency by default.
  int accountBalanceMinor(String accountId, {String? currency}) {
    final account = _database.select(
      'SELECT currency,COALESCE(opening_currency,currency) AS opening,opening_balance_minor FROM account WHERE id=?',
      <Object?>[accountId],
    );
    if (account.isEmpty) throw StateError('Unknown account $accountId');
    final code = currency ?? account.single['currency']! as String;
    final opening = account.single['opening'] == code
        ? account.single['opening_balance_minor']! as int
        : 0;
    final postings = _database.select(
      'SELECT COALESCE(SUM(p.amount_minor),0) AS total FROM account_posting p JOIN financial_event e ON e.id=p.event_id AND e.deleted_at IS NULL WHERE p.account_id=? AND p.currency=?',
      <Object?>[accountId, code],
    );
    return opening + (postings.single['total']! as int);
  }

  FinancialSummary summary({
    required List<String> ledgerIds,
    required DateTime start,
    required DateTime end,
    required String currency,
  }) {
    if (!start.isBefore(end)) throw ArgumentError('start must precede end');
    final code = CurrencyExponent.normalizeCurrency(currency);
    if (ledgerIds.isEmpty) {
      return const FinancialSummary(
        ordinaryIncomeMinor: 0,
        grossExpenseMinor: 0,
        refundMinor: 0,
        ordinaryExpenseMinor: 0,
        boundaryInflowByCurrency: <String, int>{},
        boundaryOutflowByCurrency: <String, int>{},
      );
    }
    final placeholders = List<String>.filled(ledgerIds.length, '?').join(',');
    final rows = _database.select(
      "SELECT kind,COALESCE(SUM(amount_minor),0) AS total FROM financial_event WHERE ledger_id IN ($placeholders) AND currency=? AND occurred_at>=? AND occurred_at<? AND deleted_at IS NULL GROUP BY kind",
      <Object?>[...ledgerIds, code, _utc(start), _utc(end)],
    );
    final totals = <String, int>{
      for (final row in rows) row['kind']! as String: row['total']! as int,
    };
    final grossExpense =
        (totals[EventKind.expense.value] ?? 0) +
        (totals[EventKind.transferFee.value] ?? 0);
    final refunds = totals[EventKind.refund.value] ?? 0;
    final boundaryIn = <String, int>{};
    final boundaryOut = <String, int>{};
    final transfers = _database.select(
      "SELECT source_ledger_id,destination_ledger_id,source_amount_minor,source_currency,destination_amount_minor,destination_currency FROM transfer_group WHERE occurred_at>=? AND occurred_at<? AND status='active' AND (source_ledger_id IN ($placeholders) OR destination_ledger_id IN ($placeholders))",
      <Object?>[_utc(start), _utc(end), ...ledgerIds, ...ledgerIds],
    );
    final selected = ledgerIds.toSet();
    for (final transfer in transfers) {
      final sourceSelected = selected.contains(transfer['source_ledger_id']);
      final destinationSelected = selected.contains(
        transfer['destination_ledger_id'],
      );
      if (sourceSelected == destinationSelected) continue;
      if (sourceSelected) {
        _sumCurrency(
          boundaryOut,
          transfer['source_currency']! as String,
          transfer['source_amount_minor']! as int,
        );
      } else {
        _sumCurrency(
          boundaryIn,
          transfer['destination_currency']! as String,
          transfer['destination_amount_minor']! as int,
        );
      }
    }
    return FinancialSummary(
      ordinaryIncomeMinor: totals[EventKind.income.value] ?? 0,
      grossExpenseMinor: grossExpense,
      refundMinor: refunds,
      ordinaryExpenseMinor: grossExpense - refunds,
      boundaryInflowByCurrency: boundaryIn,
      boundaryOutflowByCurrency: boundaryOut,
    );
  }

  List<LedgerView> listLedgers() {
    return _database
        .select(
          'SELECT id,name,base_currency,extra_currencies FROM ledger WHERE archived=0 AND deleted_at IS NULL ORDER BY sort_order,name,id',
        )
        .map(
          (row) => LedgerView(
            id: row['id']! as String,
            name: row['name']! as String,
            baseCurrency: row['base_currency']! as String,
            extraCurrencies: <String>[
              for (final code in (row['extra_currencies']! as String).split(
                ',',
              ))
                if (code.isNotEmpty) code,
            ],
          ),
        )
        .toList(growable: false);
  }

  /// Type of every account ever created (archived included), for exports.
  Map<String, AccountType> accountTypes() => <String, AccountType>{
    for (final row in _database.select('SELECT id,type FROM account'))
      row['id']! as String: AccountType.values.singleWhere(
        (type) => type.value == row['type'],
      ),
  };

  /// Category id -> parent category name, for exports.
  Map<String, String> categoryParentNames() => <String, String>{
    for (final row in _database.select(
      'SELECT c.id,p.name FROM category c JOIN category p ON p.id=c.parent_id',
    ))
      row['id']! as String: row['name']! as String,
  };

  List<AccountView> listAccounts(String ledgerId) {
    final balances = <String, Map<String, int>>{};
    for (final row in _database.select(
      '''
SELECT account_id,currency,SUM(amount) AS balance FROM (
  SELECT id AS account_id,COALESCE(opening_currency,currency) AS currency,opening_balance_minor AS amount
  FROM account WHERE ledger_id=?
  UNION ALL
  SELECT p.account_id,p.currency,p.amount_minor
  FROM account_posting p JOIN financial_event e ON e.id=p.event_id AND e.deleted_at IS NULL
  WHERE p.ledger_id=?
) GROUP BY account_id,currency''',
      <Object?>[ledgerId, ledgerId],
    )) {
      (balances[row['account_id']! as String] ??=
              <String, int>{})[row['currency']! as String] =
          row['balance']! as int;
    }
    return _database
        .select(
          'SELECT id,ledger_id,name,type,currency,extra_currencies FROM account WHERE ledger_id=? AND archived=0 AND deleted_at IS NULL ORDER BY sort_order,name,id',
          <Object?>[ledgerId],
        )
        .map((row) {
          final id = row['id']! as String;
          final main = row['currency']! as String;
          final extra = _splitCurrencies(row['extra_currencies']! as String);
          final held = balances[id] ?? const <String, int>{};
          return AccountView(
            id: id,
            ledgerId: row['ledger_id']! as String,
            name: row['name']! as String,
            type: AccountType.values.singleWhere(
              (type) => type.value == row['type'],
            ),
            currency: main,
            extraCurrencies: extra,
            balanceMinor: held[main] ?? 0,
            balances: <String, int>{
              main: held[main] ?? 0,
              for (final code in extra) code: held[code] ?? 0,
              // Currencies dropped from the list but still holding money.
              for (final entry in held.entries)
                if (entry.value != 0 && !extra.contains(entry.key))
                  entry.key: entry.value,
            },
          );
        })
        .toList(growable: false);
  }

  static List<String> _splitCurrencies(String value) => <String>[
    for (final code in value.split(','))
      if (code.trim().isNotEmpty) code.trim(),
  ];

  /// Sets an account's main and secondary currencies. Past entries keep
  /// their own currency, so a currency that still has entries or the
  /// opening balance cannot be removed (including a replaced main one).
  void setAccountCurrencies(
    String accountId, {
    required String currency,
    required List<String> extraCurrencies,
    required DateTime now,
  }) {
    _inTransaction(() {
      final rows = _database.select(
        'SELECT currency,COALESCE(opening_currency,currency) AS opening,opening_balance_minor,extra_currencies FROM account WHERE id=? AND deleted_at IS NULL',
        <Object?>[accountId],
      );
      if (rows.isEmpty) throw StateError('Unknown account');
      final row = rows.single;
      final main = CurrencyExponent.normalizeCurrency(currency);
      final extra = <String>{
        for (final code in extraCurrencies)
          CurrencyExponent.normalizeCurrency(code),
      }..remove(main);
      final kept = <String>{main, ...extra};
      final used = <String>{
        for (final posting in _database.select(
          'SELECT DISTINCT p.currency FROM account_posting p JOIN financial_event e ON e.id=p.event_id AND e.deleted_at IS NULL WHERE p.account_id=?',
          <Object?>[accountId],
        ))
          posting['currency']! as String,
        if (row['opening_balance_minor'] != 0) row['opening']! as String,
      };
      final dropped = used.difference(kept);
      if (dropped.isNotEmpty) {
        throw AccountCurrencyInUse(dropped.toList()..sort());
      }
      _database.execute(
        'UPDATE account SET opening_currency=COALESCE(opening_currency,currency),currency=?,extra_currencies=?,revision=revision+1,updated_at=? WHERE id=?',
        <Object?>[
          main,
          _currencyList(main, extra.toList()),
          _utc(now),
          accountId,
        ],
      );
    });
  }

  List<CategoryView> listCategories(String ledgerId, EventKind kind) {
    if (kind != EventKind.expense && kind != EventKind.income) {
      throw ArgumentError.value(kind, 'kind', 'must be expense or income');
    }
    return _database
        .select(
          'SELECT id,ledger_id,name,type,icon,color,parent_id FROM category WHERE ledger_id=? AND type=? AND hidden=0 AND archived=0 AND deleted_at IS NULL ORDER BY sort_order,name,id',
          <Object?>[ledgerId, kind.value],
        )
        .map(
          (row) => CategoryView(
            id: row['id']! as String,
            ledgerId: row['ledger_id']! as String,
            name: row['name']! as String,
            kind: _eventKind(row['type']! as String),
            icon: row['icon'] as String?,
            color: row['color'] as int?,
            parentId: row['parent_id'] as String?,
          ),
        )
        .toList(growable: false);
  }

  List<TransactionView> listTransactions({
    String? ledgerId,
    String search = '',
    int limit = 100,
  }) {
    if (limit < 1 || limit > 500) {
      throw RangeError.range(limit, 1, 500, 'limit');
    }
    final normalizedSearch = '%${search.trim().toLowerCase()}%';
    final rows = _database.select(
      '''
SELECT e.id,e.ledger_id,e.kind,e.amount_minor,e.currency,e.occurred_at,
       COALESCE(a.name,'') AS account_name,
       GROUP_CONCAT(DISTINCT c.name) AS category_name
FROM financial_event e
LEFT JOIN account_posting p ON p.event_id=e.id
LEFT JOIN account a ON a.id=p.account_id
LEFT JOIN transaction_split s ON s.event_id=e.id
LEFT JOIN category c ON c.id=s.category_id
WHERE e.deleted_at IS NULL AND e.status='active'
  AND (? IS NULL OR e.ledger_id=?)
  AND (?='%%' OR lower(e.kind) LIKE ? OR lower(COALESCE(a.name,'')) LIKE ? OR lower(COALESCE(c.name,'')) LIKE ?)
GROUP BY e.id
ORDER BY e.occurred_at DESC,e.id DESC
LIMIT ?
''',
      <Object?>[
        ledgerId,
        ledgerId,
        normalizedSearch,
        normalizedSearch,
        normalizedSearch,
        normalizedSearch,
        limit,
      ],
    );
    return rows
        .map(
          (row) => TransactionView(
            id: row['id']! as String,
            ledgerId: row['ledger_id']! as String,
            kind: _eventKind(row['kind']! as String),
            amountMinor: row['amount_minor']! as int,
            currency: row['currency']! as String,
            occurredAt: DateTime.parse(row['occurred_at']! as String),
            accountName: row['account_name']! as String,
            categoryName: row['category_name'] as String?,
          ),
        )
        .toList(growable: false);
  }

  void saveFxRate({
    required String id,
    required String fromCurrency,
    required String toCurrency,
    required String exactRate,
    required DateTime effectiveAt,
    required DateTime retrievedAt,
    required String provider,
    required int providerPriority,
    bool manual = false,
  }) {
    final rate = ExactDecimal.parse(exactRate);
    if (rate.coefficient <= BigInt.zero) {
      throw ArgumentError.value(exactRate, 'exactRate', 'must be positive');
    }
    _database.execute(
      'INSERT INTO fx_rate(id,from_currency,to_currency,exact_rate,effective_at,retrieved_at,provider,provider_priority,manual) VALUES(?,?,?,?,?,?,?,?,?)',
      <Object?>[
        id,
        CurrencyExponent.normalizeCurrency(fromCurrency),
        CurrencyExponent.normalizeCurrency(toCurrency),
        rate.toString(),
        _utc(effectiveAt),
        _utc(retrievedAt),
        provider,
        providerPriority,
        manual ? 1 : 0,
      ],
    );
  }

  HistoricalRateSelection? selectHistoricalRate({
    required String fromCurrency,
    required String toCurrency,
    required DateTime at,
  }) {
    final rows = _database.select(
      'SELECT exact_rate,effective_at FROM fx_rate WHERE from_currency=? AND to_currency=? AND effective_at<=? ORDER BY effective_at DESC,manual DESC,provider_priority ASC,retrieved_at DESC LIMIT 1',
      <Object?>[
        CurrencyExponent.normalizeCurrency(fromCurrency),
        CurrencyExponent.normalizeCurrency(toCurrency),
        _utc(at),
      ],
    );
    if (rows.isEmpty) return null;
    final effectiveAt = DateTime.parse(rows.single['effective_at']! as String);
    return HistoricalRateSelection(
      rate: rows.single['exact_rate']! as String,
      isTooOld: at.toUtc().difference(effectiveAt).inDays > 7,
    );
  }

  String exportSnapshotJson() {
    final data = <String, Object?>{
      'format': 'aurum-native-json',
      'format_version': 1,
      'schema_version': schemaVersion,
      'tables': <String, Object?>{
        for (final table in _snapshotTables)
          table: _selectAllDeterministic(table)
              .map((row) => Map<String, Object?>.from(row))
              .toList(growable: false),
      },
    };
    return jsonEncode(data);
  }

  ResultSet _selectAllDeterministic(String table) {
    final primaryKeys =
        _database
            .select('PRAGMA table_info($table)')
            .where((row) => (row['pk']! as int) > 0)
            .toList()
          ..sort(
            (left, right) =>
                (left['pk']! as int).compareTo(right['pk']! as int),
          );
    final orderBy = primaryKeys.isEmpty
        ? 'rowid'
        : primaryKeys.map((row) => '"${row['name']! as String}"').join(',');
    return _database.select('SELECT * FROM "$table" ORDER BY $orderBy');
  }

  /// Tables of the native snapshot, in foreign-key dependency order.
  static const _snapshotTables = <String>[
    'ledger',
    'account',
    'category',
    'tag',
    'import_batch',
    'transfer_group',
    'financial_event',
    'account_posting',
    'transaction_split',
    'transaction_tag',
    'refund_link',
    'reimbursement_link',
    'reconciliation',
    'debt_contract',
    'fx_rate',
    'change_log',
    'ui_preference',
  ];

  /// Tables older snapshots may lack, with the schema that introduced them.
  static const _laterTables = <String, int>{
    'ui_preference': 2,
    'import_batch': 3,
  };

  /// Restores a snapshot into an empty database.
  void restoreSnapshotJson(String source) {
    final tables = _decodeSnapshot(source);
    _inTransaction(() {
      for (final table in _snapshotTables) {
        if (rowCount(table) != 0) {
          throw StateError('Snapshot restore requires an empty database');
        }
      }
      _insertSnapshot(tables);
      _database.execute(_backfillBaseAmounts);
    });
  }

  /// Replaces every row with the snapshot's content in one transaction. The
  /// snapshot is fully validated first; any failure leaves the current data
  /// untouched.
  void replaceWithSnapshotJson(String source) {
    final tables = _decodeSnapshot(source);
    _inTransaction(() {
      for (final table in _snapshotTables.reversed) {
        _database.execute('DELETE FROM "$table"');
      }
      _insertSnapshot(tables);
      _database.execute(_backfillBaseAmounts);
      final violations = _database.select('PRAGMA foreign_key_check');
      if (violations.isNotEmpty) {
        throw const FormatException('Snapshot has broken references');
      }
    });
  }

  /// Parses and validates a snapshot without touching the database.
  static ({int schemaVersion, Map<String, int> counts}) inspectSnapshot(
    String source,
  ) {
    final decoded = _decodeSnapshotStatic(source);
    return (
      schemaVersion: decoded.schemaVersion,
      counts: <String, int>{
        for (final entry in decoded.tables.entries)
          entry.key: (entry.value as List<Object?>).length,
      },
    );
  }

  Map<String, Object?> _decodeSnapshot(String source) {
    final decoded = _decodeSnapshotStatic(source);
    for (final entry in decoded.tables.entries) {
      final allowedColumns = _database
          .select('PRAGMA table_info("${entry.key}")')
          .map((row) => row['name']! as String)
          .toSet();
      for (final row in entry.value as List<Object?>) {
        if (row is! Map<String, Object?> ||
            !allowedColumns.containsAll(row.keys)) {
          throw FormatException('Invalid row in snapshot table ${entry.key}');
        }
      }
    }
    return decoded.tables;
  }

  static ({int schemaVersion, Map<String, Object?> tables})
  _decodeSnapshotStatic(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const FormatException('Unsupported native snapshot');
    }
    if (decoded is! Map<String, Object?> ||
        decoded['format'] != 'aurum-native-json' ||
        decoded['format_version'] != 1 ||
        decoded['schema_version'] is! int ||
        (decoded['schema_version']! as int) < 1 ||
        (decoded['schema_version']! as int) > schemaVersion ||
        decoded['tables'] is! Map<String, Object?>) {
      throw const FormatException('Unsupported native snapshot');
    }
    final version = decoded['schema_version']! as int;
    final raw = decoded['tables']! as Map<String, Object?>;
    final tables = <String, Object?>{};
    for (final table in _snapshotTables) {
      final rows = raw[table];
      if (rows == null && (_laterTables[table] ?? 0) > version) continue;
      if (rows is! List<Object?>) {
        throw FormatException('Missing snapshot table $table');
      }
      tables[table] = rows;
    }
    return (schemaVersion: version, tables: tables);
  }

  void _insertSnapshot(Map<String, Object?> tables) {
    for (final table in _snapshotTables) {
      final rows = tables[table] as List<Object?>?;
      if (rows == null) continue;
      for (final rawRow in rows.cast<Map<String, Object?>>()) {
        if (rawRow.isEmpty) continue;
        final columns = rawRow.keys.toList(growable: false);
        final columnSql = columns.map((column) => '"$column"').join(',');
        final placeholders = List<String>.filled(columns.length, '?').join(',');
        _database.execute(
          'INSERT INTO "$table"($columnSql) VALUES($placeholders)',
          <Object?>[for (final column in columns) rawRow[column]],
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Import batches (table import with dedupe and undo).
  // ---------------------------------------------------------------------------

  /// Whether a row with this source identity was already recorded. Rows from
  /// this app's own export carry the original event id, which also matches
  /// entries that were never imported.
  ///
  /// Only entries still in the books count: an edited entry is followed to
  /// its current revision, and a deleted one no longer blocks a re-import.
  bool hasImportedSource(String provider, String sourceId) {
    final candidates = <String>[
      if (provider == 'aurum')
        for (final row in _database.select(
          'SELECT id FROM financial_event WHERE id=?',
          <Object?>[sourceId],
        ))
          row['id']! as String,
      for (final row in _database.select(
        'SELECT id FROM financial_event WHERE source_provider=? AND source_original_id=?',
        <Object?>[provider, sourceId],
      ))
        row['id']! as String,
    ];
    return candidates.any(_isLiveRevision);
  }

  /// Whether [eventId], or the revision that replaced it, is still active.
  bool _isLiveRevision(String eventId) {
    String? id = eventId;
    for (var hops = 0; id != null && hops < 1000; hops++) {
      final rows = _database.select(
        'SELECT deleted_at,superseded_by FROM financial_event WHERE id=?',
        <Object?>[id],
      );
      if (rows.isEmpty) return false;
      if (rows.single['deleted_at'] == null) return true;
      id = rows.single['superseded_by'] as String?;
    }
    return false;
  }

  void createImportBatch({
    required String id,
    required String ledgerId,
    required String fileName,
    required String fileSha256,
    required String format,
    required int rowCount,
    required DateTime now,
  }) {
    _database.execute(
      'INSERT INTO import_batch(id,ledger_id,file_name,file_sha256,format,row_count,imported_count,skipped_count,created_at) VALUES(?,?,?,?,?,?,0,0,?)',
      <Object?>[
        id,
        ledgerId,
        fileName,
        fileSha256,
        format,
        rowCount,
        _utc(now),
      ],
    );
  }

  void finishImportBatch(
    String id, {
    required int imported,
    required int skipped,
  }) {
    _database.execute(
      'UPDATE import_batch SET imported_count=?,skipped_count=? WHERE id=?',
      <Object?>[imported, skipped, id],
    );
  }

  /// Tags a freshly recorded event with its import provenance.
  void markImported(
    String eventId, {
    required String provider,
    required String sourceId,
    required String batchId,
  }) {
    // Duplicates are decided by content, so an earlier entry may still carry
    // this source identity (deleted, edited, or in another ledger): the
    // newest import takes it over (the pair is unique).
    _database.execute(
      'UPDATE financial_event SET source_provider=NULL,source_original_id=NULL WHERE source_provider=? AND source_original_id=?',
      <Object?>[provider, sourceId],
    );
    _database.execute(
      'UPDATE financial_event SET source_provider=?,source_original_id=?,import_batch_id=? WHERE id=?',
      <Object?>[provider, sourceId, batchId, eventId],
    );
  }

  List<ImportBatchView> listImportBatches(String ledgerId) {
    return _database
        .select(
          'SELECT * FROM import_batch WHERE ledger_id=? ORDER BY created_at DESC,id DESC',
          <Object?>[ledgerId],
        )
        .map(
          (row) => ImportBatchView(
            id: row['id']! as String,
            fileName: row['file_name']! as String,
            format: row['format']! as String,
            rowCount: row['row_count']! as int,
            importedCount: row['imported_count']! as int,
            skippedCount: row['skipped_count']! as int,
            createdAt: DateTime.parse(row['created_at']! as String),
            undoneAt: row['undone_at'] == null
                ? null
                : DateTime.parse(row['undone_at']! as String),
          ),
        )
        .toList(growable: false);
  }

  /// Removes every entry of an import batch atomically. Refuses when any of
  /// them was edited or linked since, so a later user change is never lost.
  /// Source identities are released so the file can be imported again.
  void undoImportBatch(String batchId, {required DateTime now}) {
    _inTransaction(() {
      final batch = _database.select(
        'SELECT undone_at FROM import_batch WHERE id=?',
        <Object?>[batchId],
      );
      if (batch.isEmpty) throw StateError('Unknown import batch');
      if (batch.single['undone_at'] != null) {
        throw StateError('Import batch was already undone');
      }
      final edited = _database.select(
        'SELECT 1 FROM financial_event WHERE import_batch_id=? AND superseded_by IS NOT NULL LIMIT 1',
        <Object?>[batchId],
      );
      if (edited.isNotEmpty) {
        throw const ImportUndoConflict();
      }
      final active = _database.select(
        'SELECT id FROM financial_event WHERE import_batch_id=? AND deleted_at IS NULL',
        <Object?>[batchId],
      );
      for (final row in active) {
        final id = row['id']! as String;
        // Already reversed together with an earlier transfer leg.
        final still = _database.select(
          'SELECT 1 FROM financial_event WHERE id=? AND deleted_at IS NULL',
          <Object?>[id],
        );
        if (still.isEmpty) continue;
        try {
          deleteEvent(id, now: now);
        } on StateError {
          throw const ImportUndoConflict();
        }
      }
      _database.execute(
        'UPDATE financial_event SET source_provider=NULL,source_original_id=NULL WHERE import_batch_id=?',
        <Object?>[batchId],
      );
      _database.execute(
        'UPDATE import_batch SET undone_at=? WHERE id=?',
        <Object?>[_utc(now), batchId],
      );
    });
  }

  int rowCount(String table) {
    const allowed = <String>{
      'ledger',
      'account',
      'category',
      'tag',
      'financial_event',
      'account_posting',
      'transaction_split',
      'transaction_tag',
      'transfer_group',
      'refund_link',
      'reimbursement_link',
      'reconciliation',
      'debt_contract',
      'fx_rate',
      'change_log',
      'ui_preference',
      'import_batch',
    };
    if (!allowed.contains(table)) throw ArgumentError.value(table, 'table');
    return _database
            .select('SELECT COUNT(*) AS count FROM $table')
            .single['count']!
        as int;
  }

  // ---------------------------------------------------------------------------
  // Everyday read models (local-date based, used by every screen).
  // ---------------------------------------------------------------------------

  static const _ordinaryKinds = "('income','expense','transfer_fee','refund')";

  /// Lists user-visible entries, newest first. A transfer appears once (its
  /// outgoing leg) unless only its incoming ledger is selected. Fee legs are
  /// folded into their transfer row.
  List<EntryView> listEntries({
    required List<String> ledgerIds,
    String? fromDate,
    String? toDate,
    String search = '',
    String? categoryId,
    String? accountId,
    List<EventKind>? kinds,
    String? eventId,
    int limit = 200,
    int offset = 0,
  }) {
    if (ledgerIds.isEmpty) return const <EntryView>[];
    if (limit < 1 || limit > 2000) {
      throw RangeError.range(limit, 1, 2000, 'limit');
    }
    final ledgers = List<String>.filled(ledgerIds.length, '?').join(',');
    final where = <String>[
      'e.ledger_id IN ($ledgers)',
      'e.deleted_at IS NULL',
      "e.status='active'",
      "e.kind<>'transfer_fee'",
      "NOT (e.kind='transfer_in' AND tg.source_ledger_id IN ($ledgers))",
    ];
    final args = <Object?>[...ledgerIds, ...ledgerIds];
    if (eventId != null) {
      where.add('e.id=?');
      args.add(eventId);
    }
    if (fromDate != null) {
      where.add('e.local_date>=?');
      args.add(fromDate);
    }
    if (toDate != null) {
      where.add('e.local_date<?');
      args.add(toDate);
    }
    if (kinds != null && kinds.isNotEmpty) {
      where.add(
        'e.kind IN (${List<String>.filled(kinds.length, '?').join(',')})',
      );
      args.addAll(kinds.map((kind) => kind.value));
    }
    if (categoryId != null) {
      where.add(
        'EXISTS(SELECT 1 FROM transaction_split x JOIN category xc ON xc.id=x.category_id WHERE x.event_id=e.id AND (xc.id=? OR xc.parent_id=?))',
      );
      args
        ..add(categoryId)
        ..add(categoryId);
    }
    if (accountId != null) {
      where.add(
        '(EXISTS(SELECT 1 FROM account_posting x WHERE x.event_id=e.id AND x.account_id=?) OR tg.source_account_id=? OR tg.destination_account_id=?)',
      );
      args
        ..add(accountId)
        ..add(accountId)
        ..add(accountId);
    }
    final query = search.trim().toLowerCase();
    if (query.isNotEmpty) {
      final like = '%${query.replaceAll('%', r'\%').replaceAll('_', r'\_')}%';
      where.add(
        r"(lower(COALESCE(e.note,'')) LIKE ? ESCAPE '\' OR lower(COALESCE(c.name,'')) LIKE ? ESCAPE '\' OR lower(COALESCE(a.name,'')) LIKE ? ESCAPE '\' OR lower(COALESCE(ca.name,'')) LIKE ? ESCAPE '\')",
      );
      args.addAll(<Object?>[like, like, like, like]);
    }
    args
      ..add(limit)
      ..add(offset);
    final rows = _database.select('''
SELECT e.id,e.ledger_id,e.kind,e.amount_minor,e.currency,e.occurred_at,
       e.local_date,e.note,e.revision,e.transfer_group_id,
       e.base_amount_minor,e.entered_amount_minor,e.entered_currency,
       e.fx_rate,e.fx_pending,pc.name AS parent_category_name,
       a.id AS account_id,a.name AS account_name,
       c.id AS category_id,c.name AS category_name,c.icon,c.color,
       (SELECT COUNT(*) FROM transaction_split z WHERE z.event_id=e.id) AS split_count,
       ca.id AS counter_id,ca.name AS counter_name,
       CASE WHEN e.kind='transfer_out' THEN tg.destination_amount_minor ELSE tg.source_amount_minor END AS counter_amount,
       CASE WHEN e.kind='transfer_out' THEN tg.destination_currency ELSE tg.source_currency END AS counter_currency,
       (SELECT f.amount_minor FROM financial_event f WHERE f.transfer_group_id=e.transfer_group_id AND f.kind='transfer_fee' AND f.deleted_at IS NULL) AS fee
FROM financial_event e
LEFT JOIN transfer_group tg ON tg.id=e.transfer_group_id
LEFT JOIN account a ON a.id=(SELECT p.account_id FROM account_posting p WHERE p.event_id=e.id ORDER BY p.id LIMIT 1)
LEFT JOIN account ca ON ca.id=CASE WHEN e.kind='transfer_out' THEN tg.destination_account_id WHEN e.kind='transfer_in' THEN tg.source_account_id ELSE (SELECT p.account_id FROM account_posting p WHERE p.event_id=e.id ORDER BY p.id LIMIT 1 OFFSET 1) END
LEFT JOIN transaction_split s ON s.event_id=e.id AND s.position=0
LEFT JOIN category c ON c.id=s.category_id
LEFT JOIN category pc ON pc.id=c.parent_id
WHERE ${where.join(' AND ')}
ORDER BY e.local_date DESC,e.occurred_at DESC,e.id DESC
LIMIT ? OFFSET ?
''', args);
    return rows.map(_entryFromRow).toList(growable: false);
  }

  /// Past entries whose note contains [query], one per distinct note (its most
  /// recent use), for reusing a record while typing. Notes starting with the
  /// query come first, then the most used, then the most recent.
  List<EntryView> noteSuggestions({
    required String ledgerId,
    required EventKind kind,
    required String query,
    int limit = 5,
  }) {
    final text = query.trim().toLowerCase();
    if (text.isEmpty) return const <EntryView>[];
    final escaped = text
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    // SQLite returns the bare columns (id) from the row holding MAX().
    final rows = _database.select(
      r'''
SELECT id,MAX(occurred_at) AS last_at,COUNT(*) AS uses,
  lower(trim(note)) LIKE ? ESCAPE '\' AS prefix
FROM financial_event
WHERE ledger_id=? AND kind=? AND deleted_at IS NULL AND status='active'
  AND note IS NOT NULL AND trim(note)<>''
  AND lower(note) LIKE ? ESCAPE '\'
GROUP BY trim(note)
ORDER BY prefix DESC,uses DESC,last_at DESC
LIMIT ?''',
      <Object?>['$escaped%', ledgerId, kind.value, '%$escaped%', limit],
    );
    return <EntryView>[
      for (final row in rows) ?findEntry(row['id']! as String),
    ];
  }

  EntryView? findEntry(String eventId) {
    final rows = _database.select(
      'SELECT ledger_id,kind,transfer_group_id FROM financial_event WHERE id=? AND deleted_at IS NULL',
      <Object?>[eventId],
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    var id = eventId;
    if (row['kind'] == 'transfer_in' || row['kind'] == 'transfer_fee') {
      final out = _database.select(
        "SELECT id FROM financial_event WHERE transfer_group_id=? AND kind='transfer_out' AND deleted_at IS NULL",
        <Object?>[row['transfer_group_id']],
      );
      if (out.isNotEmpty) id = out.single['id']! as String;
    }
    final ledgerId =
        _database.select(
              'SELECT ledger_id FROM financial_event WHERE id=?',
              <Object?>[id],
            ).single['ledger_id']!
            as String;
    return listEntries(
      ledgerIds: <String>[ledgerId],
      eventId: id,
      limit: 1,
    ).firstOrNull;
  }

  /// Runs [body] atomically; nested database commands join this transaction.
  T transaction<T>(T Function() body) => _inTransaction(body);

  /// Ordinary income/expense per local day in [fromDate, toDate).
  List<DailyTotal> dailyTotals({
    required List<String> ledgerIds,
    required String currency,
    required String fromDate,
    required String toDate,
  }) {
    if (ledgerIds.isEmpty) return const <DailyTotal>[];
    final ledgers = List<String>.filled(ledgerIds.length, '?').join(',');
    final rows = _database.select(
      '''
SELECT local_date,
  COALESCE(SUM(CASE WHEN kind='income' THEN base_amount_minor ELSE 0 END),0) AS income,
  COALESCE(SUM(CASE WHEN kind IN ('expense','transfer_fee') THEN base_amount_minor WHEN kind='refund' THEN -base_amount_minor ELSE 0 END),0) AS expense,
  SUM(CASE WHEN kind IN ('income','expense','refund','transfer_out') THEN 1 ELSE 0 END) AS count
FROM financial_event
WHERE ledger_id IN ($ledgers)
  AND ledger_id IN (SELECT id FROM ledger WHERE base_currency=?)
  AND local_date>=? AND local_date<?
  AND deleted_at IS NULL AND status='active'
GROUP BY local_date ORDER BY local_date
''',
      <Object?>[
        ...ledgerIds,
        CurrencyExponent.normalizeCurrency(currency),
        fromDate,
        toDate,
      ],
    );
    return rows
        .map(
          (row) => DailyTotal(
            localDate: row['local_date']! as String,
            incomeMinor: row['income']! as int,
            expenseMinor: row['expense']! as int,
            count: row['count']! as int,
          ),
        )
        .toList(growable: false);
  }

  PeriodTotals periodTotals({
    required List<String> ledgerIds,
    required String currency,
    required String fromDate,
    required String toDate,
  }) {
    if (ledgerIds.isEmpty) return PeriodTotals.zero;
    var income = 0;
    var expense = 0;
    var count = 0;
    for (final day in dailyTotals(
      ledgerIds: ledgerIds,
      currency: currency,
      fromDate: fromDate,
      toDate: toDate,
    )) {
      income += day.incomeMinor;
      expense += day.expenseMinor;
      count += day.count;
    }
    final ledgers = List<String>.filled(ledgerIds.length, '?').join(',');
    final other =
        _database.select(
              'SELECT COUNT(*) AS count FROM financial_event WHERE ledger_id IN ($ledgers) AND (base_amount_minor IS NULL OR ledger_id NOT IN (SELECT id FROM ledger WHERE base_currency=?)) AND local_date>=? AND local_date<? AND deleted_at IS NULL AND status=\'active\' AND kind IN $_ordinaryKinds',
              <Object?>[
                ...ledgerIds,
                CurrencyExponent.normalizeCurrency(currency),
                fromDate,
                toDate,
              ],
            ).single['count']!
            as int;
    return PeriodTotals(
      incomeMinor: income,
      expenseMinor: expense,
      count: count,
      otherCurrencyCount: other,
    );
  }

  /// Monthly ordinary totals keyed by `YYYY-MM` for [fromDate, toDate).
  Map<String, PeriodTotals> monthlyTotals({
    required List<String> ledgerIds,
    required String currency,
    required String fromDate,
    required String toDate,
  }) {
    final result = <String, PeriodTotals>{};
    for (final day in dailyTotals(
      ledgerIds: ledgerIds,
      currency: currency,
      fromDate: fromDate,
      toDate: toDate,
    )) {
      final key = day.localDate.substring(0, 7);
      final current = result[key] ?? PeriodTotals.zero;
      result[key] = PeriodTotals(
        incomeMinor: current.incomeMinor + day.incomeMinor,
        expenseMinor: current.expenseMinor + day.expenseMinor,
        count: current.count + day.count,
        otherCurrencyCount: 0,
      );
    }
    return result;
  }

  /// Gross classified totals per top-level category, largest first. For
  /// expense, transfer fees are reported as a synthetic category so the parts
  /// add up to gross expense; refunds are reported separately by callers.
  List<CategoryTotal> categoryTotals({
    required List<String> ledgerIds,
    required String currency,
    required EventKind kind,
    required String fromDate,
    required String toDate,
    String transferFeesLabel = 'Transfer fees',
  }) {
    if (kind != EventKind.expense && kind != EventKind.income) {
      throw ArgumentError.value(kind, 'kind');
    }
    if (ledgerIds.isEmpty) return const <CategoryTotal>[];
    final ledgers = List<String>.filled(ledgerIds.length, '?').join(',');
    final code = CurrencyExponent.normalizeCurrency(currency);
    final rows = _database.select(
      '''
SELECT COALESCE(pc.id,c.id) AS id,COALESCE(pc.name,c.name) AS name,
       COALESCE(pc.icon,c.icon) AS icon,COALESCE(pc.color,c.color) AS color,
       SUM(CASE WHEN e.base_amount_minor=e.amount_minor THEN s.amount_minor
                ELSE (s.amount_minor*e.base_amount_minor+e.amount_minor/2)/e.amount_minor END) AS total,
       COUNT(DISTINCT e.id) AS count
FROM transaction_split s
JOIN financial_event e ON e.id=s.event_id
JOIN category c ON c.id=s.category_id
LEFT JOIN category pc ON pc.id=c.parent_id
WHERE e.ledger_id IN ($ledgers) AND e.base_amount_minor IS NOT NULL
  AND e.ledger_id IN (SELECT id FROM ledger WHERE base_currency=?) AND e.kind=?
  AND e.local_date>=? AND e.local_date<? AND e.deleted_at IS NULL AND e.status='active'
GROUP BY COALESCE(pc.id,c.id)
''',
      <Object?>[...ledgerIds, code, kind.value, fromDate, toDate],
    );
    final totals = <CategoryTotal>[
      for (final row in rows)
        CategoryTotal(
          categoryId: row['id']! as String,
          name: row['name']! as String,
          icon: row['icon'] as String?,
          color: row['color'] as int?,
          totalMinor: row['total']! as int,
          count: row['count']! as int,
        ),
    ];
    if (kind == EventKind.expense) {
      final fees = _database.select(
        "SELECT COALESCE(SUM(base_amount_minor),0) AS total,COUNT(base_amount_minor) AS count FROM financial_event WHERE ledger_id IN ($ledgers) AND ledger_id IN (SELECT id FROM ledger WHERE base_currency=?) AND kind='transfer_fee' AND local_date>=? AND local_date<? AND deleted_at IS NULL AND status='active'",
        <Object?>[...ledgerIds, code, fromDate, toDate],
      ).single;
      if ((fees['count']! as int) > 0) {
        totals.add(
          CategoryTotal(
            categoryId: CategoryTotal.transferFeesId,
            name: transferFeesLabel,
            icon: 'fee',
            totalMinor: fees['total']! as int,
            count: fees['count']! as int,
          ),
        );
      }
    }
    totals.sort((a, b) => b.totalMinor.compareTo(a.totalMinor));
    return totals;
  }

  /// Total linked refunds received in [fromDate, toDate) (policy A1).
  int refundTotal({
    required List<String> ledgerIds,
    required String currency,
    required String fromDate,
    required String toDate,
  }) {
    if (ledgerIds.isEmpty) return 0;
    final ledgers = List<String>.filled(ledgerIds.length, '?').join(',');
    return _database.select(
          "SELECT COALESCE(SUM(base_amount_minor),0) AS total FROM financial_event WHERE ledger_id IN ($ledgers) AND ledger_id IN (SELECT id FROM ledger WHERE base_currency=?) AND kind='refund' AND local_date>=? AND local_date<? AND deleted_at IS NULL AND status='active'",
          <Object?>[
            ...ledgerIds,
            CurrencyExponent.normalizeCurrency(currency),
            fromDate,
            toDate,
          ],
        ).single['total']!
        as int;
  }

  /// Ordinary income/expense per currency as typed (multi-currency ledgers):
  /// amounts recorded in a secondary currency count in that currency.
  List<CurrencyTotal> currencyTotals({
    required List<String> ledgerIds,
    required String fromDate,
    required String toDate,
  }) {
    if (ledgerIds.isEmpty) return const <CurrencyTotal>[];
    final ledgers = List<String>.filled(ledgerIds.length, '?').join(',');
    final rows = _database.select(
      '''
SELECT COALESCE(entered_currency,currency) AS code,
  SUM(CASE WHEN kind='income' THEN COALESCE(entered_amount_minor,amount_minor) ELSE 0 END) AS income,
  SUM(CASE WHEN kind IN ('expense','transfer_fee') THEN COALESCE(entered_amount_minor,amount_minor) WHEN kind='refund' THEN -amount_minor ELSE 0 END) AS expense,
  SUM(CASE WHEN kind IN ('income','expense','refund') THEN 1 ELSE 0 END) AS count
FROM financial_event
WHERE ledger_id IN ($ledgers) AND local_date>=? AND local_date<?
  AND deleted_at IS NULL AND status='active' AND kind IN $_ordinaryKinds
GROUP BY code ORDER BY code
''',
      <Object?>[...ledgerIds, fromDate, toDate],
    );
    return <CurrencyTotal>[
      for (final row in rows)
        CurrencyTotal(
          currency: row['code']! as String,
          incomeMinor: row['income']! as int,
          expenseMinor: row['expense']! as int,
          count: row['count']! as int,
        ),
    ];
  }

  // ---------------------------------------------------------------------------
  // Foreign exchange: rates and converted amounts.
  // ---------------------------------------------------------------------------

  /// Remembers a retrieved rate (1 [from] = [rate] [to]) for the local
  /// [effectiveDate] (`YYYY-MM-DD`).
  void rememberFxRate({
    required String id,
    required String from,
    required String to,
    required String rate,
    required String effectiveDate,
    required String provider,
    required DateTime retrievedAt,
    bool manual = false,
  }) {
    _database.execute(
      'INSERT OR IGNORE INTO fx_rate(id,from_currency,to_currency,exact_rate,effective_at,retrieved_at,provider,provider_priority,manual) VALUES(?,?,?,?,?,?,?,?,?)',
      <Object?>[
        id,
        from,
        to,
        rate,
        effectiveDate,
        _utc(retrievedAt),
        provider,
        manual ? 0 : 1,
        manual ? 1 : 0,
      ],
    );
  }

  /// Most recently retrieved rate for a pair, optionally for one date.
  StoredFxRate? storedFxRate(String from, String to, {String? effectiveDate}) {
    final rows = _database.select(
      'SELECT exact_rate,effective_at,retrieved_at,provider FROM fx_rate WHERE from_currency=? AND to_currency=? AND manual=0${effectiveDate == null ? '' : ' AND effective_at=?'} ORDER BY retrieved_at DESC LIMIT 1',
      <Object?>[from, to, ?effectiveDate],
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    return StoredFxRate(
      rate: row['exact_rate']! as String,
      effectiveDate: row['effective_at']! as String,
      retrievedAt: DateTime.parse(row['retrieved_at']! as String),
      provider: row['provider']! as String,
    );
  }

  /// Records how an entry's amount was obtained: as typed in another
  /// currency ([enteredMinor] [enteredCurrency] at [rate]), its base amount
  /// when known, and whether a provisional rate was used.
  void setEventFx(
    String eventId, {
    int? enteredMinor,
    String? enteredCurrency,
    String? rate,
    int? baseMinor,
    bool pending = false,
  }) {
    _database.execute(
      'UPDATE financial_event SET entered_amount_minor=?,entered_currency=?,fx_rate=?,base_amount_minor=COALESCE(?,base_amount_minor),fx_pending=? WHERE id=?',
      <Object?>[
        enteredMinor,
        enteredCurrency,
        rate,
        baseMinor,
        pending ? 1 : 0,
        eventId,
      ],
    );
  }

  /// Ordinary events still needing a base amount or a final rate.
  List<FxWorkItem> fxWork({int limit = 200}) {
    return _database
        .select(
          '''
SELECT e.id,e.kind,e.amount_minor,e.currency,e.entered_amount_minor,
       e.entered_currency,e.fx_rate,e.fx_pending,e.local_date,
       e.base_amount_minor,l.base_currency
FROM financial_event e JOIN ledger l ON l.id=e.ledger_id
WHERE e.deleted_at IS NULL AND e.status='active' AND e.kind IN $_ordinaryKinds
  AND (e.fx_pending=1 OR e.base_amount_minor IS NULL)
ORDER BY e.local_date LIMIT ?
''',
          <Object?>[limit],
        )
        .map(
          (row) => FxWorkItem(
            eventId: row['id']! as String,
            kind: _eventKind(row['kind']! as String),
            amountMinor: row['amount_minor']! as int,
            currency: row['currency']! as String,
            enteredMinor: row['entered_amount_minor'] as int?,
            enteredCurrency: row['entered_currency'] as String?,
            rate: row['fx_rate'] as String?,
            pending: row['fx_pending'] == 1,
            localDate: row['local_date']! as String,
            baseCurrency: row['base_currency']! as String,
            baseMinor: row['base_amount_minor'] as int?,
          ),
        )
        .toList(growable: false);
  }

  /// Applies a recomputed conversion to an event recorded in another
  /// currency: the account amount (posting and category split follow) and
  /// the base amount. Audited in the change log.
  void revalueEvent(
    String eventId, {
    required int amountMinor,
    required int? baseMinor,
    required String? rate,
    required bool pending,
    required DateTime now,
  }) {
    if (amountMinor <= 0) {
      throw ArgumentError.value(amountMinor, 'amountMinor', 'must be > 0');
    }
    _inTransaction(() {
      final rows = _database.select(
        'SELECT amount_minor,revision FROM financial_event WHERE id=? AND deleted_at IS NULL',
        <Object?>[eventId],
      );
      if (rows.isEmpty) return;
      final old = rows.single['amount_minor']! as int;
      final revision = (rows.single['revision']! as int) + 1;
      if (old != amountMinor) {
        _database.execute(
          'UPDATE account_posting SET amount_minor=CASE WHEN amount_minor<0 THEN -? ELSE ? END WHERE event_id=?',
          <Object?>[amountMinor, amountMinor, eventId],
        );
        final splits = _database.select(
          'SELECT id,amount_minor FROM transaction_split WHERE event_id=? ORDER BY position',
          <Object?>[eventId],
        );
        var remaining = amountMinor;
        for (var i = 0; i < splits.length; i++) {
          final share = i == splits.length - 1
              ? remaining
              : ExactDecimal.roundHalfEven(
                  BigInt.from(splits[i]['amount_minor']! as int) *
                      BigInt.from(amountMinor),
                  BigInt.from(old),
                ).toInt();
          remaining -= share;
          _database.execute(
            'UPDATE transaction_split SET amount_minor=? WHERE id=?',
            <Object?>[share, splits[i]['id']],
          );
        }
      }
      _database.execute(
        'UPDATE financial_event SET amount_minor=?,base_amount_minor=?,fx_rate=COALESCE(?,fx_rate),fx_pending=?,revision=?,updated_at=? WHERE id=?',
        <Object?>[
          amountMinor,
          baseMinor,
          rate,
          pending ? 1 : 0,
          revision,
          _utc(now),
          eventId,
        ],
      );
      _logChange('financial_event', eventId, revision, 'revalue', _utc(now));
    });
  }

  // ---------------------------------------------------------------------------
  // Everyday mutations.
  // ---------------------------------------------------------------------------

  /// Soft-deletes an event with an audit entry. Deleting any leg of a transfer
  /// reverses the whole group atomically (policy E1); an expense that still has
  /// active refunds/reimbursements cannot be deleted without them.
  void deleteEvent(String eventId, {required DateTime now}) {
    _inTransaction(() {
      final rows = _database.select(
        'SELECT kind,revision,transfer_group_id FROM financial_event WHERE id=? AND deleted_at IS NULL',
        <Object?>[eventId],
      );
      if (rows.isEmpty) throw StateError('Event is not active');
      final row = rows.single;
      final at = _utc(now);
      final groupId = row['transfer_group_id'] as String?;
      if (groupId != null) {
        final legs = _database.select(
          'SELECT id,revision FROM financial_event WHERE transfer_group_id=? AND deleted_at IS NULL',
          <Object?>[groupId],
        );
        for (final leg in legs) {
          _softDelete(leg['id']! as String, leg['revision']! as int, at);
        }
        _database.execute(
          "UPDATE transfer_group SET status='reversed',revision=revision+1 WHERE id=?",
          <Object?>[groupId],
        );
        return;
      }
      _requireNoActiveLinks(eventId);
      _softDelete(eventId, row['revision']! as int, at);
    });
  }

  /// Replaces an ordinary income/expense with a corrected revision. The old
  /// row is tombstoned with `superseded_by` so history stays auditable.
  void reviseClassified({
    required String eventId,
    required String newEventId,
    required String accountId,
    required EventKind kind,
    required Money amount,
    required DateTime occurredAt,
    required String localDate,
    required String timezone,
    required Map<String, int> splits,
    String? note,
    required DateTime now,
  }) {
    _inTransaction(() {
      final rows = _database.select(
        "SELECT ledger_id,kind,revision FROM financial_event WHERE id=? AND deleted_at IS NULL AND kind IN ('expense','income')",
        <Object?>[eventId],
      );
      if (rows.isEmpty) throw StateError('Event cannot be revised');
      _requireNoActiveLinks(eventId);
      final revision = rows.single['revision']! as int;
      _softDelete(eventId, revision, _utc(now), supersededBy: newEventId);
      _recordClassified(
        eventId: newEventId,
        ledgerId: rows.single['ledger_id']! as String,
        accountId: accountId,
        amount: amount,
        kind: kind,
        occurredAt: occurredAt,
        localDate: localDate,
        timezone: timezone,
        splits: splits,
        tagIds: const <String>[],
        note: note,
        revision: revision + 1,
      );
    });
  }

  void _softDelete(
    String eventId,
    int revision,
    String at, {
    String? supersededBy,
  }) {
    _database.execute(
      'UPDATE financial_event SET deleted_at=?,updated_at=?,superseded_by=? WHERE id=?',
      <Object?>[at, at, supersededBy, eventId],
    );
    _logChange(
      'financial_event',
      eventId,
      revision,
      supersededBy == null ? 'delete' : 'revise',
      at,
    );
  }

  void _requireNoActiveLinks(String eventId) {
    final linked =
        _database
                .select(
                  '''
SELECT COUNT(*) AS count FROM (
  SELECT refund_event_id AS id FROM refund_link WHERE original_event_id=?
  UNION ALL
  SELECT reimbursement_event_id FROM reimbursement_link WHERE original_event_id=?
) l JOIN financial_event e ON e.id=l.id AND e.deleted_at IS NULL
''',
                  <Object?>[eventId, eventId],
                )
                .single['count']!
            as int;
    if (linked > 0) {
      throw StateError(
        'Delete its linked refunds or reimbursements before changing it',
      );
    }
  }

  void renameLedger(String id, String name, {required DateTime now}) {
    _updateNamed('ledger', id, name, now);
  }

  /// Soft-deletes a ledger with its entries, accounts and categories in one
  /// transaction. Rows stay in the database (tombstoned) for the change log,
  /// but import identities are released so the same file can be imported
  /// into another ledger later.
  void deleteLedger(String id, {required DateTime now}) {
    _inTransaction(() {
      final rows = _database.select(
        'SELECT revision FROM ledger WHERE id=? AND deleted_at IS NULL',
        <Object?>[id],
      );
      if (rows.isEmpty) throw StateError('Unknown ledger');
      final at = _utc(now);
      // Entries of this ledger, plus the other half of any transfer that
      // crosses into another ledger.
      final events = _database.select(
        'SELECT id,revision FROM financial_event WHERE deleted_at IS NULL AND (ledger_id=? OR transfer_group_id IN (SELECT transfer_group_id FROM financial_event WHERE ledger_id=? AND transfer_group_id IS NOT NULL))',
        <Object?>[id, id],
      );
      for (final event in events) {
        final eventId = event['id']! as String;
        final revision = (event['revision']! as int) + 1;
        _database.execute(
          'UPDATE financial_event SET deleted_at=?,updated_at=?,revision=?,source_provider=NULL,source_original_id=NULL WHERE id=?',
          <Object?>[at, at, revision, eventId],
        );
        _logChange('financial_event', eventId, revision, 'delete', at);
      }
      for (final table in const <String>['account', 'category']) {
        _database.execute(
          'UPDATE $table SET deleted_at=?,updated_at=?,revision=revision+1 WHERE ledger_id=? AND deleted_at IS NULL',
          <Object?>[at, at, id],
        );
      }
      final revision = (rows.single['revision']! as int) + 1;
      _database.execute(
        'UPDATE ledger SET deleted_at=?,updated_at=?,revision=? WHERE id=?',
        <Object?>[at, at, revision, id],
      );
      _logChange('ledger', id, revision, 'delete', at);
    });
  }

  void updateAccount({
    required String id,
    required String name,
    required AccountType type,
    required DateTime now,
  }) {
    _inTransaction(() {
      final rows = _database.select(
        'SELECT type FROM account WHERE id=? AND deleted_at IS NULL',
        <Object?>[id],
      );
      if (rows.isEmpty) throw StateError('Unknown account');
      final current = AccountType.values.singleWhere(
        (value) => value.value == rows.single['type'],
      );
      // Posting signs depend on asset vs liability; switching would silently
      // invert history.
      if (current.isLiability != type.isLiability) {
        throw StateError('Cannot switch between asset and liability types');
      }
      _database.execute(
        'UPDATE account SET name=?,type=?,updated_at=?,revision=revision+1 WHERE id=?',
        <Object?>[name.trim(), type.value, _utc(now), id],
      );
    });
  }

  void archiveAccount(String id, {required DateTime now}) {
    _database.execute(
      'UPDATE account SET archived=1,updated_at=?,revision=revision+1 WHERE id=?',
      <Object?>[_utc(now), id],
    );
  }

  void updateCategory({
    required String id,
    required String name,
    String? icon,
    int? color,
    required DateTime now,
  }) {
    _database.execute(
      'UPDATE category SET name=?,icon=?,color=?,updated_at=?,revision=revision+1 WHERE id=?',
      <Object?>[name.trim(), icon, color, _utc(now), id],
    );
  }

  /// Archived categories disappear from pickers but keep historical splits.
  void archiveCategory(String id, {required DateTime now}) {
    _database.execute(
      'UPDATE category SET archived=1,updated_at=?,revision=revision+1 WHERE id=?',
      <Object?>[_utc(now), id],
    );
  }

  void reorderCategories(List<String> orderedIds, {required DateTime now}) {
    _inTransaction(() {
      for (var index = 0; index < orderedIds.length; index++) {
        _database.execute(
          'UPDATE category SET sort_order=?,updated_at=? WHERE id=?',
          <Object?>[index, _utc(now), orderedIds[index]],
        );
      }
    });
  }

  void _updateNamed(String table, String id, String name, DateTime now) {
    if (name.trim().isEmpty) throw ArgumentError('Name must not be empty');
    _database.execute(
      'UPDATE $table SET name=?,updated_at=?,revision=revision+1 WHERE id=?',
      <Object?>[name.trim(), _utc(now), id],
    );
  }

  Map<String, String> readPreferences() => <String, String>{
    for (final row in _database.select('SELECT key,value FROM ui_preference'))
      row['key']! as String: row['value']! as String,
  };

  void writePreference(String key, String? value, {required DateTime now}) {
    if (value == null) {
      _database.execute('DELETE FROM ui_preference WHERE key=?', <Object?>[
        key,
      ]);
      return;
    }
    _database.execute(
      'INSERT INTO ui_preference(key,value,updated_at) VALUES(?,?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value,updated_at=excluded.updated_at',
      <Object?>[key, value, _utc(now)],
    );
  }

  static EntryView _entryFromRow(Row row) => EntryView(
    id: row['id']! as String,
    ledgerId: row['ledger_id']! as String,
    kind: _eventKind(row['kind']! as String),
    amountMinor: row['amount_minor']! as int,
    currency: row['currency']! as String,
    occurredAt: DateTime.parse(row['occurred_at']! as String),
    localDate: row['local_date']! as String,
    revision: row['revision']! as int,
    note: row['note'] as String?,
    accountId: row['account_id'] as String?,
    accountName: row['account_name'] as String?,
    categoryId: row['category_id'] as String?,
    categoryName: row['category_name'] as String?,
    categoryIcon: row['icon'] as String?,
    categoryColor: row['color'] as int?,
    splitCount: row['split_count']! as int,
    transferGroupId: row['transfer_group_id'] as String?,
    counterAccountId: row['counter_id'] as String?,
    counterAccountName: row['counter_name'] as String?,
    counterAmountMinor: row['counter_amount'] as int?,
    counterCurrency: row['counter_currency'] as String?,
    feeMinor: row['fee'] as int?,
    baseAmountMinor: row['base_amount_minor'] as int?,
    enteredAmountMinor: row['entered_amount_minor'] as int?,
    enteredCurrency: row['entered_currency'] as String?,
    fxRate: row['fx_rate'] as String?,
    fxPending: row['fx_pending'] == 1,
    parentCategoryName: row['parent_category_name'] as String?,
  );

  void _recordClassified({
    required String eventId,
    required String ledgerId,
    required String accountId,
    required Money amount,
    required EventKind kind,
    required DateTime occurredAt,
    required String localDate,
    required String timezone,
    required Map<String, int> splits,
    required List<String> tagIds,
    String? note,
    int revision = 1,
  }) {
    _requirePositive(amount);
    _inTransaction(() {
      final account = _requireAccount(accountId, ledgerId, amount.currency);
      if (splits.isNotEmpty &&
          splits.values.fold<int>(0, (sum, value) => sum + value) !=
              amount.minorUnits) {
        throw StateError('Category splits must equal the classified amount');
      }
      _insertEvent(
        id: eventId,
        ledgerId: ledgerId,
        kind: kind,
        amount: amount,
        occurredAt: occurredAt,
        localDate: localDate,
        timezone: timezone,
        note: note,
        revision: revision,
      );
      final delta = switch ((kind, account.type.isLiability)) {
        (EventKind.expense, false) => -amount.minorUnits,
        (EventKind.expense, true) => amount.minorUnits,
        (EventKind.income, false) => amount.minorUnits,
        (EventKind.income, true) => -amount.minorUnits,
        _ => throw StateError('Unsupported classified kind'),
      };
      _insertPosting(
        id: '$eventId:primary',
        eventId: eventId,
        accountId: accountId,
        ledgerId: ledgerId,
        money: Money.fromMinor(delta, amount.currency),
        role: kind.value,
      );
      var position = 0;
      for (final entry in splits.entries) {
        final category = _database.select(
          'SELECT ledger_id,type FROM category WHERE id=?',
          <Object?>[entry.key],
        );
        if (category.isEmpty ||
            category.single['ledger_id'] != ledgerId ||
            category.single['type'] != kind.value) {
          throw StateError('Split category does not match ledger/type');
        }
        _database.execute(
          'INSERT INTO transaction_split(id,event_id,category_id,amount_minor,position) VALUES(?,?,?,?,?)',
          <Object?>[
            '$eventId:split:$position',
            eventId,
            entry.key,
            entry.value,
            position,
          ],
        );
        position++;
      }
      for (final tagId in tagIds) {
        final tag = _database.select(
          'SELECT owner_scope,ledger_id FROM tag WHERE id=? AND deleted_at IS NULL',
          <Object?>[tagId],
        );
        if (tag.isEmpty ||
            (tag.single['owner_scope'] == 'ledger' &&
                tag.single['ledger_id'] != ledgerId)) {
          throw StateError('Tag does not belong to the event ledger');
        }
        _database.execute(
          'INSERT INTO transaction_tag(event_id,tag_id) VALUES(?,?)',
          <Object?>[eventId, tagId],
        );
      }
    });
  }

  static bool _accountHolds(Row account, String currency) =>
      account['currency'] == currency ||
      _splitCurrencies(account['extra_currencies']! as String)
          .contains(currency);

  _AccountRecord _requireAccount(
    String accountId,
    String ledgerId,
    String currency,
  ) {
    final rows = _database.select(
      'SELECT ledger_id,type,currency,extra_currencies FROM account WHERE id=? AND archived=0',
      <Object?>[accountId],
    );
    if (rows.isEmpty ||
        rows.single['ledger_id'] != ledgerId ||
        !_accountHolds(rows.single, currency)) {
      throw StateError('Account does not match ledger/currency');
    }
    final typeValue = rows.single['type']! as String;
    return _AccountRecord(
      type: AccountType.values.singleWhere((type) => type.value == typeValue),
    );
  }

  void _insertEvent({
    required String id,
    required String ledgerId,
    required EventKind kind,
    required Money amount,
    required DateTime occurredAt,
    required String localDate,
    required String timezone,
    String? transferGroupId,
    String? note,
    int revision = 1,
  }) {
    final now = _utc(occurredAt);
    final trimmedNote = note?.trim();
    _database.execute(
      'INSERT INTO financial_event(id,ledger_id,kind,amount_minor,currency,occurred_at,local_date,timezone,transfer_group_id,status,note,revision,created_at,updated_at) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
      <Object?>[
        id,
        ledgerId,
        kind.value,
        amount.minorUnits,
        amount.currency,
        now,
        localDate,
        timezone,
        transferGroupId,
        'active',
        trimmedNote == null || trimmedNote.isEmpty ? null : trimmedNote,
        revision,
        now,
        now,
      ],
    );
    // Events in the ledger's base currency report at face value; others
    // get a converted base amount from the FX service.
    _database.execute(
      'UPDATE financial_event SET base_amount_minor=amount_minor WHERE id=? AND currency=(SELECT base_currency FROM ledger WHERE ledger.id=financial_event.ledger_id)',
      <Object?>[id],
    );
    _logChange('financial_event', id, revision, 'create', now);
  }

  void _logChange(
    String entityType,
    String entityId,
    int revision,
    String operation,
    String logicalAt,
  ) {
    _database.execute(
      'INSERT INTO change_log(id,entity_type,entity_id,entity_revision,operation,logical_at,payload_digest) VALUES(?,?,?,?,?,?,?)',
      <Object?>[
        '$entityId:$operation:$revision',
        entityType,
        entityId,
        revision,
        operation,
        logicalAt,
        '$entityType:$entityId:$revision:$operation',
      ],
    );
  }

  void _insertPosting({
    required String id,
    required String eventId,
    required String accountId,
    required String ledgerId,
    required Money money,
    required String role,
  }) {
    _database.execute(
      'INSERT INTO account_posting(id,event_id,account_id,ledger_id,amount_minor,currency,posting_role) VALUES(?,?,?,?,?,?,?)',
      <Object?>[
        id,
        eventId,
        accountId,
        ledgerId,
        money.minorUnits,
        money.currency,
        role,
      ],
    );
  }

  T _inTransaction<T>(T Function() body) {
    if (_transactionDepth > 0) {
      _transactionDepth++;
      try {
        return body();
      } finally {
        _transactionDepth--;
      }
    }
    _database.execute('BEGIN IMMEDIATE');
    _transactionDepth = 1;
    try {
      final result = body();
      _database.execute('COMMIT');
      return result;
    } catch (_) {
      _database.execute('ROLLBACK');
      rethrow;
    } finally {
      _transactionDepth = 0;
    }
  }

  static void _requirePositive(Money money) {
    if (money.minorUnits <= 0) {
      throw ArgumentError.value(money.minorUnits, 'amount', 'must be positive');
    }
  }

  static void _sumCurrency(
    Map<String, int> values,
    String currency,
    int amount,
  ) {
    values[currency] = (values[currency] ?? 0) + amount;
  }

  static String _utc(DateTime value) => value.toUtc().toIso8601String();

  static String _hex(List<int> bytes) =>
      bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();

  static EventKind _eventKind(String value) =>
      EventKind.values.singleWhere((kind) => kind.value == value);

  /// Applies each numbered migration in its own transaction so a failure
  /// leaves the database at the last fully applied version.
  static const _migrations = <int, String>{
    1: _migration001,
    2: _migration002,
    3: _migration003,
    4: _migration004,
    5: _migration005,
  };

  /// DDL for one numbered migration; exposed so tests can build databases at
  /// older schema versions and verify upgrade paths.
  @visibleForTesting
  static String migrationScript(int version) => _migrations[version]!;

  static void _migrate(CommonDatabase database, {required int from}) {
    for (var version = from + 1; version <= schemaVersion; version++) {
      database.execute('BEGIN IMMEDIATE');
      try {
        database.execute(_migrations[version]!);
        database.userVersion = version;
        database.execute('COMMIT');
      } catch (_) {
        database.execute('ROLLBACK');
        rethrow;
      }
    }
  }
}

class _AccountRecord {
  const _AccountRecord({required this.type});

  final AccountType type;
}

const _migration001 = r'''
CREATE TABLE ledger(
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  base_currency TEXT NOT NULL CHECK(length(base_currency)=3),
  archived INTEGER NOT NULL DEFAULT 0 CHECK(archived IN (0,1)),
  sort_order INTEGER NOT NULL DEFAULT 0,
  fiscal_year_month INTEGER NOT NULL DEFAULT 1 CHECK(fiscal_year_month BETWEEN 1 AND 12),
  week_start INTEGER NOT NULL DEFAULT 1 CHECK(week_start BETWEEN 1 AND 7),
  settlement_day INTEGER NOT NULL DEFAULT 1 CHECK(settlement_day BETWEEN 1 AND 31),
  revision INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT
) STRICT;

CREATE TABLE account(
  id TEXT PRIMARY KEY,
  ledger_id TEXT NOT NULL REFERENCES ledger(id) ON DELETE RESTRICT,
  name TEXT NOT NULL,
  type TEXT NOT NULL,
  currency TEXT NOT NULL CHECK(length(currency)=3),
  opening_balance_minor INTEGER NOT NULL,
  opening_date TEXT NOT NULL,
  archived INTEGER NOT NULL DEFAULT 0 CHECK(archived IN (0,1)),
  revision INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT
) STRICT;

CREATE TABLE category(
  id TEXT PRIMARY KEY,
  ledger_id TEXT NOT NULL REFERENCES ledger(id) ON DELETE RESTRICT,
  parent_id TEXT REFERENCES category(id) ON DELETE RESTRICT,
  type TEXT NOT NULL CHECK(type IN ('expense','income')),
  name TEXT NOT NULL,
  icon TEXT,
  color INTEGER,
  sort_order INTEGER NOT NULL DEFAULT 0,
  hidden INTEGER NOT NULL DEFAULT 0 CHECK(hidden IN (0,1)),
  archived INTEGER NOT NULL DEFAULT 0 CHECK(archived IN (0,1)),
  revision INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  CHECK(parent_id IS NULL OR parent_id<>id)
) STRICT;

CREATE TABLE tag(
  id TEXT PRIMARY KEY,
  owner_scope TEXT NOT NULL CHECK(owner_scope IN ('global','ledger')),
  ledger_id TEXT REFERENCES ledger(id) ON DELETE RESTRICT,
  name TEXT NOT NULL,
  color INTEGER,
  revision INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  CHECK((owner_scope='global' AND ledger_id IS NULL) OR (owner_scope='ledger' AND ledger_id IS NOT NULL))
) STRICT;

CREATE TABLE transfer_group(
  id TEXT PRIMARY KEY,
  source_ledger_id TEXT NOT NULL REFERENCES ledger(id),
  source_account_id TEXT NOT NULL REFERENCES account(id),
  destination_ledger_id TEXT NOT NULL REFERENCES ledger(id),
  destination_account_id TEXT NOT NULL REFERENCES account(id),
  source_amount_minor INTEGER NOT NULL CHECK(source_amount_minor>0),
  source_currency TEXT NOT NULL,
  destination_amount_minor INTEGER NOT NULL CHECK(destination_amount_minor>0),
  destination_currency TEXT NOT NULL,
  exact_rate TEXT NOT NULL,
  occurred_at TEXT NOT NULL,
  status TEXT NOT NULL CHECK(status IN ('active','reversed')),
  revision INTEGER NOT NULL DEFAULT 1,
  CHECK(source_account_id<>destination_account_id)
) STRICT;

CREATE TABLE financial_event(
  id TEXT PRIMARY KEY,
  ledger_id TEXT NOT NULL REFERENCES ledger(id) ON DELETE RESTRICT,
  kind TEXT NOT NULL,
  amount_minor INTEGER NOT NULL CHECK(amount_minor>0),
  currency TEXT NOT NULL CHECK(length(currency)=3),
  occurred_at TEXT NOT NULL,
  local_date TEXT NOT NULL,
  timezone TEXT NOT NULL,
  transfer_group_id TEXT REFERENCES transfer_group(id) ON DELETE RESTRICT,
  status TEXT NOT NULL CHECK(status IN ('active','reversed')),
  source_provider TEXT,
  source_original_id TEXT,
  revision INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  UNIQUE(source_provider,source_original_id)
) STRICT;

CREATE TABLE account_posting(
  id TEXT PRIMARY KEY,
  event_id TEXT NOT NULL REFERENCES financial_event(id) ON DELETE RESTRICT,
  account_id TEXT NOT NULL REFERENCES account(id) ON DELETE RESTRICT,
  ledger_id TEXT NOT NULL REFERENCES ledger(id) ON DELETE RESTRICT,
  amount_minor INTEGER NOT NULL,
  currency TEXT NOT NULL CHECK(length(currency)=3),
  posting_role TEXT NOT NULL
) STRICT;

CREATE TABLE transaction_split(
  id TEXT PRIMARY KEY,
  event_id TEXT NOT NULL REFERENCES financial_event(id) ON DELETE RESTRICT,
  category_id TEXT NOT NULL REFERENCES category(id) ON DELETE RESTRICT,
  amount_minor INTEGER NOT NULL CHECK(amount_minor>0),
  position INTEGER NOT NULL,
  UNIQUE(event_id,position)
) STRICT;

CREATE TABLE transaction_tag(
  event_id TEXT NOT NULL REFERENCES financial_event(id) ON DELETE CASCADE,
  tag_id TEXT NOT NULL REFERENCES tag(id) ON DELETE RESTRICT,
  PRIMARY KEY(event_id,tag_id)
) STRICT, WITHOUT ROWID;

CREATE TABLE refund_link(
  id TEXT PRIMARY KEY,
  original_event_id TEXT NOT NULL REFERENCES financial_event(id) ON DELETE RESTRICT,
  refund_event_id TEXT NOT NULL UNIQUE REFERENCES financial_event(id) ON DELETE RESTRICT,
  amount_minor INTEGER NOT NULL CHECK(amount_minor>0),
  created_at TEXT NOT NULL,
  CHECK(original_event_id<>refund_event_id)
) STRICT;

CREATE TABLE reimbursement_link(
  id TEXT PRIMARY KEY,
  original_event_id TEXT NOT NULL REFERENCES financial_event(id) ON DELETE RESTRICT,
  reimbursement_event_id TEXT NOT NULL UNIQUE REFERENCES financial_event(id) ON DELETE RESTRICT,
  amount_minor INTEGER NOT NULL CHECK(amount_minor>0),
  created_at TEXT NOT NULL
) STRICT;

CREATE TABLE reconciliation(
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES account(id) ON DELETE RESTRICT,
  statement_balance_minor INTEGER NOT NULL,
  statement_at TEXT NOT NULL,
  computed_before_minor INTEGER NOT NULL,
  variance_minor INTEGER NOT NULL,
  adjustment_event_id TEXT REFERENCES financial_event(id) ON DELETE RESTRICT,
  created_at TEXT NOT NULL
) STRICT;

CREATE TABLE debt_contract(
  id TEXT PRIMARY KEY,
  ledger_id TEXT NOT NULL REFERENCES ledger(id) ON DELETE RESTRICT,
  account_id TEXT NOT NULL REFERENCES account(id) ON DELETE RESTRICT,
  counterparty TEXT NOT NULL,
  original_principal_minor INTEGER NOT NULL CHECK(original_principal_minor>0),
  currency TEXT NOT NULL,
  due_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
) STRICT;

CREATE TABLE fx_rate(
  id TEXT PRIMARY KEY,
  from_currency TEXT NOT NULL,
  to_currency TEXT NOT NULL,
  exact_rate TEXT NOT NULL,
  effective_at TEXT NOT NULL,
  retrieved_at TEXT NOT NULL,
  provider TEXT NOT NULL,
  provider_priority INTEGER NOT NULL,
  manual INTEGER NOT NULL CHECK(manual IN (0,1)),
  UNIQUE(from_currency,to_currency,effective_at,provider,retrieved_at)
) STRICT;

CREATE TABLE change_log(
  id TEXT PRIMARY KEY,
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  entity_revision INTEGER NOT NULL,
  operation TEXT NOT NULL,
  logical_at TEXT NOT NULL,
  payload_digest TEXT NOT NULL
) STRICT;

CREATE INDEX idx_event_ledger_time ON financial_event(ledger_id,occurred_at,id);
CREATE INDEX idx_posting_account_event ON account_posting(account_id,event_id);
CREATE INDEX idx_event_kind_time ON financial_event(kind,occurred_at);
CREATE INDEX idx_event_transfer ON financial_event(transfer_group_id);
CREATE INDEX idx_split_category ON transaction_split(category_id,event_id);
CREATE INDEX idx_refund_original ON refund_link(original_event_id);
CREATE INDEX idx_fx_lookup ON fx_rate(from_currency,to_currency,effective_at DESC);
CREATE INDEX idx_change_entity ON change_log(entity_type,entity_id,entity_revision);
''';

const _migration002 = r"""
ALTER TABLE financial_event ADD COLUMN note TEXT;
ALTER TABLE financial_event ADD COLUMN superseded_by TEXT;
ALTER TABLE account ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0;
CREATE TABLE ui_preference(
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at TEXT NOT NULL
) STRICT;
CREATE INDEX idx_event_ledger_local_date ON financial_event(ledger_id,local_date,occurred_at);
CREATE INDEX idx_posting_event ON account_posting(event_id);
""";

const _backfillBaseAmounts =
    'UPDATE financial_event SET base_amount_minor=amount_minor WHERE base_amount_minor IS NULL AND currency=(SELECT base_currency FROM ledger WHERE ledger.id=financial_event.ledger_id)';

/// Multi-currency ledgers: secondary currencies per ledger; per event the
/// amount as typed, the base-currency amount used by every report, the rate
/// applied and whether it was a provisional (offline) rate.
const _migration004 = r"""
ALTER TABLE ledger ADD COLUMN extra_currencies TEXT NOT NULL DEFAULT '';
ALTER TABLE financial_event ADD COLUMN base_amount_minor INTEGER;
ALTER TABLE financial_event ADD COLUMN entered_amount_minor INTEGER CHECK(entered_amount_minor IS NULL OR entered_amount_minor>0);
ALTER TABLE financial_event ADD COLUMN entered_currency TEXT CHECK(entered_currency IS NULL OR length(entered_currency)=3);
ALTER TABLE financial_event ADD COLUMN fx_rate TEXT;
ALTER TABLE financial_event ADD COLUMN fx_pending INTEGER NOT NULL DEFAULT 0 CHECK(fx_pending IN (0,1));
UPDATE financial_event SET base_amount_minor=amount_minor WHERE currency=(SELECT base_currency FROM ledger WHERE ledger.id=financial_event.ledger_id);
CREATE INDEX idx_event_fx_work ON financial_event(fx_pending,base_amount_minor);
CREATE INDEX idx_fx_rate_pair ON fx_rate(from_currency,to_currency,retrieved_at);
""";

/// Multi-currency accounts: secondary currencies per account, and the
/// currency of the opening balance once the main currency has changed (null
/// means the account's currency).
const _migration005 = r"""
ALTER TABLE account ADD COLUMN extra_currencies TEXT NOT NULL DEFAULT '';
ALTER TABLE account ADD COLUMN opening_currency TEXT CHECK(opening_currency IS NULL OR length(opening_currency)=3);
CREATE INDEX idx_posting_account_currency ON account_posting(account_id,currency);
""";

const _migration003 = r"""
CREATE TABLE import_batch(
  id TEXT PRIMARY KEY,
  ledger_id TEXT NOT NULL REFERENCES ledger(id) ON DELETE RESTRICT,
  file_name TEXT NOT NULL,
  file_sha256 TEXT NOT NULL,
  format TEXT NOT NULL,
  row_count INTEGER NOT NULL CHECK(row_count>=0),
  imported_count INTEGER NOT NULL CHECK(imported_count>=0),
  skipped_count INTEGER NOT NULL CHECK(skipped_count>=0),
  created_at TEXT NOT NULL,
  undone_at TEXT
) STRICT;
ALTER TABLE financial_event ADD COLUMN import_batch_id TEXT REFERENCES import_batch(id);
CREATE INDEX idx_event_import_batch ON financial_event(import_batch_id);
CREATE INDEX idx_import_batch_ledger ON import_batch(ledger_id,created_at);
""";

/// Thrown when removing account currencies that still have entries.
class AccountCurrencyInUse implements Exception {
  const AccountCurrencyInUse(this.currencies);

  final List<String> currencies;

  @override
  String toString() =>
      'Currencies still used by entries: ${currencies.join(', ')}';
}
