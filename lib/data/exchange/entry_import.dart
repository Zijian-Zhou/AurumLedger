import 'dart:typed_data';

import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/core/money/amount_text.dart';
import 'package:accounting_app/data/exchange/table_codec.dart';
import 'package:crypto/crypto.dart' as crypto;

/// Columns the importer understands.
enum ImportField {
  id,
  date,
  time,
  type,
  amount,
  currency,
  account,
  accountType,
  toAccount,
  toAccountType,
  toAmount,
  fee,
  category,
  parentCategory,
  note,
}

enum DateOrder { ymd, dmy, mdy }

enum RowStatus { ready, duplicate, unsupported, error }

/// Why a row cannot be imported; the UI localizes these.
enum ImportIssue {
  missingDate,
  badDate,
  missingAmount,
  badAmount,
  zeroAmount,
  unknownType,
  unsupportedType,
  missingAccount,
  missingToAccount,
  sameAccount,
  currencyMismatch,
  missingToAmount,
  badFee,
  unsupportedMovement,
}

/// A decoded input file.
class ImportSource {
  ImportSource._(this.fileName, this.format, this.sha256, this.table);

  /// Decodes CSV (UTF-8) or XLSX by extension. Throws [FormatException] for
  /// anything else or for unreadable content.
  factory ImportSource.read(String fileName, Uint8List bytes) {
    final lower = fileName.toLowerCase();
    final TextTable table;
    final String format;
    try {
      if (lower.endsWith('.xlsx')) {
        table = TableCodec.decodeXlsx(bytes);
        format = 'xlsx';
      } else if (lower.endsWith('.csv') ||
          lower.endsWith('.txt') ||
          lower.endsWith('.tsv')) {
        table = TableCodec.decodeCsv(bytes);
        format = 'csv';
      } else {
        throw const FormatException('Unsupported file type');
      }
    } on FormatException {
      rethrow;
    } catch (error) {
      throw FormatException('Unreadable file: $error');
    }
    if (table.length < 2) throw const FormatException('No data rows');
    return ImportSource._(
      fileName,
      format,
      crypto.sha256.convert(bytes).toString(),
      table,
    );
  }

  final String fileName;
  final String format;
  final String sha256;
  final TextTable table;

  List<String> get header => table.first;
  List<List<String>> get rows => table.sublist(1);
}

/// Which column feeds each field, plus the date interpretation.
class ImportMapping {
  const ImportMapping(
    this.columns,
    this.dateOrder, {
    this.dateOrderAmbiguous = false,
  });

  final Map<ImportField, int> columns;
  final DateOrder dateOrder;

  /// Every date read so far fits both day-first and month-first.
  final bool dateOrderAmbiguous;

  ImportMapping withColumn(ImportField field, int? column) {
    final next = Map<ImportField, int>.of(columns)..remove(field);
    if (column != null) {
      next.removeWhere((_, index) => index == column);
      next[field] = column;
    }
    return ImportMapping(
      next,
      dateOrder,
      dateOrderAmbiguous: dateOrderAmbiguous,
    );
  }

  ImportMapping withDateOrder(DateOrder order) =>
      ImportMapping(columns, order, dateOrderAmbiguous: dateOrderAmbiguous);

  bool get isUsable =>
      columns.containsKey(ImportField.date) &&
      columns.containsKey(ImportField.amount);

  static const _aliases = <ImportField, List<String>>{
    ImportField.id: <String>[
      'id',
      'transactionid',
      'eventid',
      '流水号',
      '交易号',
      '编号',
      '交易单号',
    ],
    ImportField.date: <String>[
      'date',
      'transactiondate',
      'bookingdate',
      'datetime',
      '日期',
      '交易日期',
      '记账日期',
      '交易时间',
    ],
    ImportField.time: <String>['time', '时间'],
    ImportField.type: <String>[
      'type',
      'kind',
      'direction',
      '类型',
      '收支类型',
      '收/支',
      '收支',
      '交易类型',
    ],
    ImportField.amount: <String>[
      'amount',
      'value',
      'sum',
      '金额',
      '金额(元)',
      '交易金额',
    ],
    ImportField.currency: <String>['currency', '币种', '货币'],
    ImportField.account: <String>[
      'account',
      'fromaccount',
      'paymentmethod',
      '账户',
      '支付方式',
      '资金账户',
      '转出账户',
      '收/付款方式',
    ],
    ImportField.accountType: <String>['accounttype', '账户类型'],
    ImportField.toAccount: <String>['toaccount', '转入账户', '目标账户'],
    ImportField.toAccountType: <String>['toaccounttype', '转入账户类型'],
    ImportField.toAmount: <String>[
      'toamount',
      'receivedamount',
      '转入金额',
      '到账金额',
    ],
    ImportField.fee: <String>['fee', 'fees', '手续费'],
    ImportField.category: <String>[
      'category',
      'subcategory',
      '二级分类',
      '分类',
      '类别',
      '子分类',
    ],
    ImportField.parentCategory: <String>['parentcategory', '一级分类', '父分类', '大类'],
    ImportField.note: <String>[
      'note',
      'notes',
      'memo',
      'description',
      'remark',
      'remarks',
      '备注',
      '说明',
      '描述',
      '商品说明',
    ],
  };

  static String _normalize(String header) => header
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s_\-]'), '')
      .replaceAll('（', '(')
      .replaceAll('）', ')');

  /// Suggests a mapping from header names and guesses the date order from
  /// the data.
  static ImportMapping detect(ImportSource source) {
    final normalized = source.header.map(_normalize).toList();
    final columns = <ImportField, int>{};
    final used = <int>{};
    for (final field in ImportField.values) {
      for (final alias in _aliases[field]!) {
        final index = normalized.indexOf(_normalize(alias));
        if (index >= 0 && !used.contains(index)) {
          columns[field] = index;
          used.add(index);
          break;
        }
      }
    }
    final dateColumn = columns[ImportField.date];
    var dayFirst = false;
    var monthFirst = false;
    if (dateColumn != null) {
      for (final row in source.rows) {
        if (dateColumn >= row.length) continue;
        final match = _dmyPattern.firstMatch(row[dateColumn].trim());
        if (match == null) continue;
        final first = int.parse(match.group(1)!);
        final second = int.parse(match.group(2)!);
        if (first > 12) dayFirst = true;
        if (second > 12) monthFirst = true;
      }
    }
    final usesDmy =
        dateColumn != null &&
        source.rows.any(
          (row) =>
              dateColumn < row.length &&
              _dmyPattern.hasMatch(row[dateColumn].trim()),
        );
    final order = monthFirst && !dayFirst ? DateOrder.mdy : DateOrder.dmy;
    return ImportMapping(
      columns,
      usesDmy ? order : DateOrder.ymd,
      dateOrderAmbiguous: usesDmy && !dayFirst && !monthFirst,
    );
  }

  static final _dmyPattern = RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4})');
}

/// A ready-to-record entry resolved from one row.
class ImportedEntry {
  const ImportedEntry({
    required this.kind,
    required this.amountMinor,
    required this.currency,
    required this.date,
    required this.timeOfDay,
    required this.accountKey,
    required this.toAccountKey,
    required this.toAmountMinor,
    required this.feeMinor,
    required this.categoryName,
    required this.parentCategoryName,
    required this.note,
    required this.provider,
    required this.sourceId,
  });

  /// [EventKind.expense], [EventKind.income] or [EventKind.transferOut].
  final EventKind kind;
  final int amountMinor;
  final String currency;
  final DateTime date;
  final Duration? timeOfDay;

  /// Lower-cased account names; resolved to ids at commit.
  final String accountKey;
  final String? toAccountKey;
  final int? toAmountMinor;
  final int feeMinor;
  final String? categoryName;
  final String? parentCategoryName;
  final String? note;
  final String provider;
  final String sourceId;
}

class ImportRowResult {
  const ImportRowResult({
    required this.line,
    required this.status,
    required this.cells,
    this.issue,
    this.entry,
  });

  /// 1-based line in the file (header is line 1).
  final int line;
  final RowStatus status;
  final List<String> cells;
  final ImportIssue? issue;
  final ImportedEntry? entry;
}

/// An account the import will create.
class NewAccount {
  NewAccount(this.name, this.type, this.currency);

  final String name;
  final AccountType type;

  /// Main currency: the first one its rows use.
  final String currency;

  /// Further currencies its rows use, in order of appearance.
  final List<String> extraCurrencies = <String>[];

  List<String> get currencies => <String>[currency, ...extraCurrencies];
}

/// Currencies an existing account will gain because its rows use them.
class AccountCurrencyAddition {
  const AccountCurrencyAddition(this.account, this.currencies);

  final AccountView account;
  final List<String> currencies;
}

/// A category the import will create (optionally under a parent).
class NewCategory {
  const NewCategory(this.name, this.kind, this.parentName);

  final String name;
  final EventKind kind;
  final String? parentName;
}

class ImportPlan {
  const ImportPlan({
    required this.source,
    required this.mapping,
    required this.ledger,
    required this.rows,
    required this.newAccounts,
    required this.newCategories,
    this.addedCurrencies = const <AccountCurrencyAddition>[],
  });

  final ImportSource source;
  final ImportMapping mapping;
  final LedgerView ledger;
  final List<ImportRowResult> rows;
  final List<NewAccount> newAccounts;
  final List<NewCategory> newCategories;
  final List<AccountCurrencyAddition> addedCurrencies;

  int count(RowStatus status) =>
      rows.where((row) => row.status == status).length;
  int get readyCount => count(RowStatus.ready);
  int get skippedCount => rows.length - readyCount;
}

/// Validates a whole file against the target ledger without writing.
class ImportPlanner {
  ImportPlanner(this.database);

  final FinancialDatabase database;

  ImportPlan plan(
    ImportSource source,
    ImportMapping mapping,
    LedgerView ledger,
  ) {
    final accounts = <String, AccountView>{
      for (final account in database.listAccounts(ledger.id))
        account.name.trim().toLowerCase(): account,
    };
    final categoryNames = <EventKind, Set<String>>{
      for (final kind in const <EventKind>[EventKind.expense, EventKind.income])
        kind: <String>{
          for (final category in database.listCategories(ledger.id, kind))
            category.name.trim().toLowerCase(),
        },
    };
    final newAccounts = <String, NewAccount>{};
    final newCategories = <String, NewCategory>{};
    final occurrences = <String, int>{};
    // Duplicates are found by content, never by id: what the ledger already
    // holds (live entries only), counted so same-day twins stay distinct.
    final existing = <String, int>{};
    for (var offset = 0; ; offset += 2000) {
      final page = database.listEntries(
        ledgerIds: <String>[ledger.id],
        limit: 2000,
        offset: offset,
      );
      for (final entry in page) {
        final key = _contentKey(
          entry.localDate,
          entry.kind,
          entry.amountMinor,
          entry.currency,
          entry.accountName ?? '',
          entry.note,
        );
        existing[key] = (existing[key] ?? 0) + 1;
      }
      if (page.length < 2000) break;
    }
    final seenContent = <String, int>{};
    final results = <ImportRowResult>[];

    String cell(List<String> row, ImportField field) {
      final index = mapping.columns[field];
      if (index == null || index >= row.length) return '';
      return row[index].trim();
    }

    // Currencies existing accounts gain because their rows use them.
    final added = <String, List<String>>{};

    // Unifies type for accounts that do not exist yet, so the first row that
    // mentions a new account decides its type and main currency; later
    // currencies become its other currencies. Existing accounts gain the
    // currencies their rows use.
    ({AccountType type, String currency, List<String> currencies, bool isNew})?
    accountInfo(String key) {
      final existing = accounts[key];
      if (existing != null) {
        return (
          type: existing.type,
          currency: existing.currency,
          currencies: <String>[...existing.currencies, ...?added[key]],
          isNew: false,
        );
      }
      final pending = newAccounts[key];
      if (pending != null) {
        return (
          type: pending.type,
          currency: pending.currency,
          currencies: pending.currencies,
          isNew: true,
        );
      }
      return null;
    }

    void addCurrency(String key, String currency) {
      final pending = newAccounts[key];
      if (pending != null && !pending.currencies.contains(currency)) {
        pending.extraCurrencies.add(currency);
      }
      final existing = accounts[key];
      if (existing != null &&
          !existing.holds(currency) &&
          !(added[key]?.contains(currency) ?? false)) {
        (added[key] ??= <String>[]).add(currency);
      }
    }

    for (var index = 0; index < source.rows.length; index++) {
      final row = source.rows[index];
      final line = index + 2;
      ImportRowResult fail(
        ImportIssue issue, {
        RowStatus status = RowStatus.error,
      }) =>
          ImportRowResult(line: line, status: status, cells: row, issue: issue);

      // --- type & sign ------------------------------------------------------
      final rawAmount = cell(row, ImportField.amount);
      if (rawAmount.isEmpty) {
        results.add(fail(ImportIssue.missingAmount));
        continue;
      }
      final typeText = cell(row, ImportField.type);
      EventKind? kind;
      if (typeText.isNotEmpty) {
        final parsed = _kindOf(typeText);
        if (parsed == null) {
          results.add(fail(ImportIssue.unknownType));
          continue;
        }
        if (parsed == EventKind.refund) {
          results.add(
            fail(ImportIssue.unsupportedType, status: RowStatus.unsupported),
          );
          continue;
        }
        kind = parsed;
      }

      // --- account & currency ----------------------------------------------
      final accountName = cell(row, ImportField.account);
      if (accountName.isEmpty) {
        results.add(fail(ImportIssue.missingAccount));
        continue;
      }
      final accountKey = accountName.toLowerCase();
      final columnCurrency = cell(row, ImportField.currency).toUpperCase();
      final known = accountInfo(accountKey);
      if (columnCurrency.isNotEmpty &&
          !RegExp(r'^[A-Z]{3}$').hasMatch(columnCurrency)) {
        results.add(fail(ImportIssue.currencyMismatch));
        continue;
      }
      final currency = columnCurrency.isNotEmpty
          ? columnCurrency
          : (known?.currency ?? ledger.baseCurrency);

      // --- amount -------------------------------------------------------------
      final signed = AmountText.parseMinor(rawAmount, currency);
      if (signed == null) {
        results.add(fail(ImportIssue.badAmount));
        continue;
      }
      if (signed == 0) {
        results.add(fail(ImportIssue.zeroAmount));
        continue;
      }
      kind ??= signed < 0 ? EventKind.expense : EventKind.income;
      final amount = signed.abs();

      // --- date ---------------------------------------------------------------
      final rawDate = cell(row, ImportField.date);
      if (rawDate.isEmpty) {
        results.add(fail(ImportIssue.missingDate));
        continue;
      }
      final parsedDate = _parseDate(rawDate, mapping.dateOrder);
      if (parsedDate == null) {
        results.add(fail(ImportIssue.badDate));
        continue;
      }
      final timeText = cell(row, ImportField.time);
      final timeOfDay = timeText.isEmpty
          ? parsedDate.time
          : _parseTime(timeText);

      // --- transfers ----------------------------------------------------------
      String? toKey;
      int? toAmount;
      var fee = 0;
      final accountType =
          known?.type ??
          _accountTypeOf(cell(row, ImportField.accountType)) ??
          _guessType(accountName);
      if (kind == EventKind.transferOut) {
        final toName = cell(row, ImportField.toAccount);
        if (toName.isEmpty) {
          results.add(fail(ImportIssue.missingToAccount));
          continue;
        }
        toKey = toName.toLowerCase();
        if (toKey == accountKey) {
          results.add(fail(ImportIssue.sameAccount));
          continue;
        }
        final toKnown = accountInfo(toKey);
        final toType =
            toKnown?.type ??
            _accountTypeOf(cell(row, ImportField.toAccountType)) ??
            _guessType(toName);
        // Received in the transfer's currency when the destination holds it
        // (or will be created with it), else in its main currency.
        final toCurrency =
            toKnown == null ||
                toKnown.currencies.contains(currency) ||
                toKnown.isNew
            ? currency
            : toKnown.currency;
        final feeText = cell(row, ImportField.fee);
        if (feeText.isNotEmpty) {
          final parsedFee = AmountText.parseMinor(feeText, currency);
          if (parsedFee == null || parsedFee < 0) {
            results.add(fail(ImportIssue.badFee));
            continue;
          }
          fee = parsedFee;
        }
        if (toCurrency != currency) {
          final parsedTo = AmountText.parseMinor(
            cell(row, ImportField.toAmount),
            toCurrency,
          );
          if (parsedTo == null || parsedTo <= 0) {
            results.add(fail(ImportIssue.missingToAmount));
            continue;
          }
          toAmount = parsedTo;
        }
        final liability = accountType.isLiability || toType.isLiability;
        if (liability &&
            (accountType == AccountType.credit ||
                toCurrency != currency ||
                fee > 0 ||
                (accountType.isLiability && toType.isLiability))) {
          results.add(fail(ImportIssue.unsupportedMovement));
          continue;
        }
        if (toKnown == null) {
          newAccounts[toKey] = NewAccount(toName, toType, toCurrency);
        } else {
          addCurrency(toKey, toCurrency);
        }
      }
      if (known == null) {
        newAccounts[accountKey] = NewAccount(
          accountName,
          accountType,
          currency,
        );
      } else {
        addCurrency(accountKey, currency);
      }

      // --- category -----------------------------------------------------------
      String? categoryName;
      String? parentName;
      if (kind != EventKind.transferOut) {
        final name = cell(row, ImportField.category);
        final parent = cell(row, ImportField.parentCategory);
        categoryName = name.isNotEmpty
            ? name
            : (parent.isNotEmpty ? parent : null);
        parentName = name.isNotEmpty && parent.isNotEmpty ? parent : null;
        if (categoryName != null &&
            !categoryNames[kind]!.contains(categoryName.toLowerCase())) {
          final key = '${kind.value}|${categoryName.toLowerCase()}';
          newCategories.putIfAbsent(
            key,
            () => NewCategory(categoryName!, kind!, parentName),
          );
        }
      }
      final note = cell(row, ImportField.note);

      // --- identity & dedupe ------------------------------------------------
      final idText = cell(row, ImportField.id);
      final String provider;
      final String sourceId;
      if (idText.isNotEmpty) {
        // Ids from this app's own export are event UUIDs; other tools' ids
        // live in their own namespace.
        provider = _uuid.hasMatch(idText) ? 'aurum' : 'source-id';
        sourceId = idText;
      } else {
        provider = 'fingerprint-v1';
        final base = <String>[
          _dateKey(parsedDate.date),
          kind.value,
          '$amount',
          currency,
          accountKey,
          toKey ?? '',
          (categoryName ?? '').toLowerCase(),
          note,
        ].join('|');
        // Same-day, same-amount purchases are distinct rows: the n-th copy
        // in a file keeps its own identity, so re-imports still dedupe.
        final nth = (occurrences[base] ?? 0) + 1;
        occurrences[base] = nth;
        sourceId = '$base#$nth';
      }
      final entry = ImportedEntry(
        kind: kind,
        amountMinor: amount,
        currency: currency,
        date: parsedDate.date,
        timeOfDay: timeOfDay,
        accountKey: accountKey,
        toAccountKey: toKey,
        toAmountMinor: toAmount,
        feeMinor: fee,
        categoryName: categoryName,
        parentCategoryName: parentName,
        note: note.isEmpty ? null : note,
        provider: provider,
        sourceId: sourceId,
      );
      final content = _contentKey(
        _dateKey(parsedDate.date),
        kind,
        amount,
        currency,
        accountName,
        note,
      );
      final copy = (seenContent[content] ?? 0) + 1;
      seenContent[content] = copy;
      // The n-th identical row is a duplicate when the ledger already holds
      // at least n such entries.
      final duplicate = copy <= (existing[content] ?? 0);
      results.add(
        ImportRowResult(
          line: line,
          status: duplicate ? RowStatus.duplicate : RowStatus.ready,
          cells: row,
          entry: entry,
        ),
      );
    }

    // Accounts/categories only needed by rows that will actually import.
    final neededAccounts = <String>{};
    final neededCategories = <String>{};
    final gained = <String, Set<String>>{};
    for (final row in results.where((row) => row.status == RowStatus.ready)) {
      final entry = row.entry!;
      neededAccounts.add(entry.accountKey);
      final existing = accounts[entry.accountKey];
      if (existing != null && !existing.holds(entry.currency)) {
        (gained[entry.accountKey] ??= <String>{}).add(entry.currency);
      }
      if (entry.toAccountKey != null) neededAccounts.add(entry.toAccountKey!);
      if (entry.categoryName != null) {
        neededCategories.add(
          '${entry.kind.value}|${entry.categoryName!.toLowerCase()}',
        );
      }
    }
    return ImportPlan(
      source: source,
      mapping: mapping,
      ledger: ledger,
      rows: results,
      newAccounts: <NewAccount>[
        for (final entry in newAccounts.entries)
          if (neededAccounts.contains(entry.key)) entry.value,
      ],
      newCategories: <NewCategory>[
        for (final entry in newCategories.entries)
          if (neededCategories.contains(entry.key)) entry.value,
      ],
      addedCurrencies: <AccountCurrencyAddition>[
        for (final entry in gained.entries)
          AccountCurrencyAddition(
            accounts[entry.key]!,
            entry.value.toList()..sort(),
          ),
      ],
    );
  }

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  static EventKind? _kindOf(String text) {
    final value = text.trim().toLowerCase().replaceAll(RegExp(r'[\s_\-]'), '');
    const expense = <String>{
      'expense',
      'expenses',
      'out',
      'outflow',
      'spend',
      'spending',
      'payment',
      '支出',
      '支',
      '消费',
      '付款',
    };
    const income = <String>{
      'income',
      'in',
      'inflow',
      'deposit',
      '收入',
      '收',
      '入账',
    };
    const transfer = <String>{
      'transfer',
      'transferout',
      'transferin',
      'cardrepayment',
      'debtrepayment',
      'debtborrowing',
      'repayment',
      '转账',
      '转帐',
      '还款',
      '借款',
      '借入',
      '内部转账',
    };
    const unsupported = <String>{
      'refund',
      'reimbursement',
      'adjustment',
      'reversal',
      'transferfee',
      '退款',
      '报销',
      '余额调整',
    };
    if (expense.contains(value)) return EventKind.expense;
    if (income.contains(value)) return EventKind.income;
    if (transfer.contains(value)) return EventKind.transferOut;
    if (unsupported.contains(value)) return EventKind.refund;
    return null;
  }

  static AccountType? _accountTypeOf(String text) {
    final value = text.trim().toLowerCase();
    for (final type in AccountType.values) {
      if (type.value == value || type.name.toLowerCase() == value) return type;
    }
    return null;
  }

  static AccountType _guessType(String name) {
    final value = name.toLowerCase();
    if (value.contains('cash') || value.contains('现金')) return AccountType.cash;
    if (value.contains('credit') || value.contains('信用')) {
      return AccountType.credit;
    }
    if (value.contains('loan') || value.contains('贷') || value.contains('借款')) {
      return AccountType.debt;
    }
    if (value.contains('wallet') ||
        value.contains('支付宝') ||
        value.contains('微信') ||
        value.contains('paypal')) {
      return AccountType.eWallet;
    }
    return AccountType.bank;
  }

  /// Date, type, amount, currency, account and note: what makes two entries
  /// the same record. Category is left out because imports may remap it.
  static String _contentKey(
    String date,
    EventKind kind,
    int amountMinor,
    String currency,
    String account,
    String? note,
  ) => <String>[
    date,
    // Transfers come back as card repayments, loans and so on: any movement
    // between accounts matches any other.
    switch (kind) {
      EventKind.expense || EventKind.income => kind.value,
      _ => 'move',
    },
    '${amountMinor.abs()}',
    currency.toUpperCase(),
    account.trim().toLowerCase(),
    (note ?? '').trim().toLowerCase(),
  ].join('');

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  static final _ymd = RegExp(
    r'^(\d{4})\s*[-/.年]\s*(\d{1,2})\s*[-/.月]\s*(\d{1,2})\s*日?(?:[ T]+(.+))?$',
  );
  static final _dmy = RegExp(
    r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4})(?:[ T]+(.+))?$',
  );
  static final _compact = RegExp(r'^(\d{4})(\d{2})(\d{2})$');

  /// Calendar date plus an optional time of day. Excel serial day numbers are
  /// accepted (1900 date system).
  static ({DateTime date, Duration? time})? _parseDate(
    String text,
    DateOrder order,
  ) {
    final value = text.trim();
    int year;
    int month;
    int day;
    String? rest;
    final ymd = _ymd.firstMatch(value);
    final dmy = _dmy.firstMatch(value);
    final compact = _compact.firstMatch(value);
    if (ymd != null) {
      year = int.parse(ymd.group(1)!);
      month = int.parse(ymd.group(2)!);
      day = int.parse(ymd.group(3)!);
      rest = ymd.group(4);
    } else if (dmy != null) {
      final first = int.parse(dmy.group(1)!);
      final second = int.parse(dmy.group(2)!);
      year = int.parse(dmy.group(3)!);
      if (order == DateOrder.mdy) {
        month = first;
        day = second;
      } else {
        day = first;
        month = second;
      }
      rest = dmy.group(4);
    } else if (compact != null) {
      year = int.parse(compact.group(1)!);
      month = int.parse(compact.group(2)!);
      day = int.parse(compact.group(3)!);
    } else {
      final serial = int.tryParse(value) ?? double.tryParse(value)?.floor();
      if (serial == null || serial < 20000 || serial > 80000) return null;
      final date = DateTime.utc(1899, 12, 30).add(Duration(days: serial));
      return (date: DateTime(date.year, date.month, date.day), time: null);
    }
    if (month < 1 || month > 12 || day < 1 || year < 1900 || year > 2200) {
      return null;
    }
    final date = DateTime(year, month, day);
    if (date.month != month || date.day != day) return null;
    Duration? time;
    if (rest != null && rest.trim().isNotEmpty) {
      time = _parseTime(rest);
      if (time == null) return null;
    }
    return (date: date, time: time);
  }

  static Duration? _parseTime(String text) {
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})(?::(\d{2}))?(?:\.\d+)?\s*(am|pm|AM|PM)?$',
    ).firstMatch(text.trim());
    if (match == null) return null;
    var hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    final second = int.parse(match.group(3) ?? '0');
    final meridiem = match.group(4)?.toLowerCase();
    if (meridiem != null) {
      if (hour < 1 || hour > 12) return null;
      hour = hour % 12 + (meridiem == 'pm' ? 12 : 0);
    }
    if (hour > 23 || minute > 59 || second > 59) return null;
    return Duration(hours: hour, minutes: minute, seconds: second);
  }
}
