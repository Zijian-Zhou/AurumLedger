import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/core/money/exact_money.dart';
import 'package:accounting_app/data/exchange/entry_import.dart';
import 'package:accounting_app/shared/category_style.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:uuid/uuid.dart';

/// What the entry screen submits. Amounts are already exact minor units.
class EntryDraft {
  const EntryDraft({
    required this.kind,
    required this.amountMinor,
    required this.accountId,
    required this.date,
    this.categoryId,
    this.toAccountId,
    this.toAmountMinor,
    this.feeMinor = 0,
    this.note,
    this.timeOfDay,
    this.enteredMinor,
    this.enteredCurrency,
    this.fxRate,
    this.fxPending = false,
    this.currency,
    this.toCurrency,
  });

  /// [EventKind.expense], [EventKind.income] or [EventKind.transferOut].
  final EventKind kind;
  final int amountMinor;
  final String accountId;
  final DateTime date;
  final String? categoryId;
  final String? toAccountId;

  /// Received amount for cross-currency transfers; defaults to [amountMinor].
  final int? toAmountMinor;
  final int feeMinor;
  final String? note;

  /// Explicit local time of day (imports); otherwise chosen automatically.
  final Duration? timeOfDay;

  /// Amount as typed in a currency other than the account's; [amountMinor]
  /// is then its conversion at [fxRate] (1 entered = rate account).
  final int? enteredMinor;
  final String? enteredCurrency;
  final String? fxRate;

  /// [fxRate] is the last known rate (offline); recomputed when online.
  final bool fxPending;

  /// Which of the account's currencies [amountMinor] (and the fee) is in;
  /// null means the account's main currency.
  final String? currency;

  /// Currency received by a transfer's destination account; null picks the
  /// source currency when the destination holds it, else its main currency.
  final String? toCurrency;
}

/// Application facade over [FinancialDatabase]: generates ids, local dates and
/// timestamps, and notifies listeners after every committed change.
class BookStore {
  BookStore(
    this.database, {
    required this.onChanged,
    DateTime Function()? clock,
    this._uuid = const Uuid(),
  }) : _clock = clock ?? DateTime.now;

  final FinancialDatabase database;
  final void Function() onChanged;
  final DateTime Function() _clock;
  final Uuid _uuid;

  DateTime now() => _clock();

  // --- Ledgers & setup -------------------------------------------------------

  /// Creates a ledger with one opening account and the localized default
  /// category set, atomically. Returns the new ledger id.
  String createLedger({
    required String name,
    required String currency,
    required bool chinese,
    List<String> extraCurrencies = const <String>[],
    String? accountName,
    AccountType accountType = AccountType.bank,
    int openingBalanceMinor = 0,
  }) {
    final at = now();
    final ledgerId = _uuid.v4();
    final code = CurrencyExponent.normalizeCurrency(currency);
    database.transaction(() {
      database.createLedger(
        id: ledgerId,
        name: name.trim(),
        baseCurrency: code,
        extraCurrencies: extraCurrencies,
        now: at,
      );
      if (accountName != null && accountName.trim().isNotEmpty) {
        database.createAccount(
          id: _uuid.v4(),
          ledgerId: ledgerId,
          name: accountName.trim(),
          type: accountType,
          currency: code,
          openingBalanceMinor: openingBalanceMinor,
          openingDate: at,
          now: at,
        );
      }
      var order = 0;
      for (final preset in CategoryPreset.defaults) {
        database.createCategory(
          id: _uuid.v4(),
          ledgerId: ledgerId,
          name: preset.name(chinese: chinese),
          type: preset.kind,
          icon: preset.icon,
          color: preset.color,
          sortOrder: order++,
          now: at,
        );
      }
    });
    onChanged();
    return ledgerId;
  }

  void renameLedger(String id, String name) {
    database.renameLedger(id, name, now: now());
    onChanged();
  }

  /// Deletes a ledger with all its entries, accounts and categories.
  void deleteLedger(String id) {
    database.deleteLedger(id, now: now());
    onChanged();
  }

  /// Sets a ledger's base and secondary currencies. A new base currency
  /// keeps the old one as a secondary currency and re-converts reports.
  void setLedgerCurrencies(
    String id,
    List<String> extraCurrencies, {
    String? baseCurrency,
  }) {
    final ledger = database.listLedgers().firstWhere((l) => l.id == id);
    final base = baseCurrency ?? ledger.baseCurrency;
    if (base == ledger.baseCurrency) {
      database.setLedgerCurrencies(id, extraCurrencies, now: now());
    } else {
      database.setLedgerBaseCurrency(
        id,
        base,
        extraCurrencies: <String>[ledger.baseCurrency, ...extraCurrencies],
        now: now(),
      );
    }
    onChanged();
  }

  // --- Accounts --------------------------------------------------------------

  String createAccount({
    required String ledgerId,
    required String name,
    required AccountType type,
    required String currency,
    int openingBalanceMinor = 0,
    List<String> extraCurrencies = const <String>[],
  }) {
    final at = now();
    final id = _uuid.v4();
    database.createAccount(
      id: id,
      ledgerId: ledgerId,
      name: name.trim(),
      type: type,
      currency: currency,
      extraCurrencies: extraCurrencies,
      openingBalanceMinor: openingBalanceMinor,
      openingDate: at,
      now: at,
    );
    onChanged();
    return id;
  }

  /// Changes an account's main and secondary currencies; past entries keep
  /// their currency. Throws [AccountCurrencyInUse] when removing a currency
  /// that still has entries.
  void setAccountCurrencies(
    String id, {
    required String currency,
    required List<String> extraCurrencies,
  }) {
    database.setAccountCurrencies(
      id,
      currency: currency,
      extraCurrencies: extraCurrencies,
      now: now(),
    );
    onChanged();
  }

  void updateAccount({
    required String id,
    required String name,
    required AccountType type,
  }) {
    database.updateAccount(id: id, name: name, type: type, now: now());
    onChanged();
  }

  void archiveAccount(String id) {
    database.archiveAccount(id, now: now());
    onChanged();
  }

  /// Sets the account's balance to [balanceMinor] through an audited
  /// reconciliation adjustment (never by rewriting history).
  void reconcile({
    required String accountId,
    required String currency,
    required int balanceMinor,
  }) {
    final at = now();
    database.reconcileAccount(
      reconciliationId: _uuid.v4(),
      adjustmentEventId: _uuid.v4(),
      accountId: accountId,
      statementBalance: Money.fromMinor(balanceMinor, currency),
      statementAt: at,
      localDate: Dates.key(at),
      timezone: at.timeZoneName,
    );
    onChanged();
  }

  // --- Categories ------------------------------------------------------------

  String createCategory({
    required String ledgerId,
    required String name,
    required EventKind kind,
    required String icon,
    required int color,
    String? parentId,
  }) {
    final id = _uuid.v4();
    final count = database.listCategories(ledgerId, kind).length;
    database.createCategory(
      id: id,
      ledgerId: ledgerId,
      parentId: parentId,
      name: name.trim(),
      type: kind,
      icon: icon,
      color: color,
      sortOrder: count,
      now: now(),
    );
    onChanged();
    return id;
  }

  /// Renames default categories the user never renamed into the display
  /// language (they are stored in the language active at ledger creation).
  /// Returns the number renamed.
  int localizeDefaultCategories({required bool chinese}) {
    var renamed = 0;
    final at = now();
    database.transaction(() {
      for (final ledger in database.listLedgers()) {
        for (final kind in const <EventKind>[
          EventKind.expense,
          EventKind.income,
        ]) {
          for (final category in database.listCategories(ledger.id, kind)) {
            final preset = CategoryPreset.defaults
                .where(
                  (p) =>
                      p.kind == kind &&
                      p.name(chinese: !chinese) == category.name &&
                      p.name(chinese: chinese) != category.name,
                )
                .firstOrNull;
            if (preset == null) continue;
            database.updateCategory(
              id: category.id,
              name: preset.name(chinese: chinese),
              icon: category.icon ?? preset.icon,
              color: category.color ?? preset.color,
              now: at,
            );
            renamed++;
          }
        }
      }
    });
    if (renamed > 0) onChanged();
    return renamed;
  }

  void updateCategory({
    required String id,
    required String name,
    required String icon,
    required int color,
  }) {
    database.updateCategory(
      id: id,
      name: name,
      icon: icon,
      color: color,
      now: now(),
    );
    onChanged();
  }

  void archiveCategory(String id) {
    database.archiveCategory(id, now: now());
    onChanged();
  }

  void reorderCategories(List<String> ids) {
    database.reorderCategories(ids, now: now());
    onChanged();
  }

  // --- Entries ---------------------------------------------------------------

  /// Records a new entry; returns the id of its primary event.
  String addEntry(EntryDraft draft) {
    final id = database.transaction(() => _insert(draft));
    onChanged();
    return id;
  }

  /// Replaces [existing] with [draft] atomically. Ordinary entries become a
  /// new audited revision; transfers are reversed and re-created (policy E1).
  String updateEntry(EntryView existing, EntryDraft draft) {
    final id = database.transaction(() {
      final sameShape =
          !existing.isTransfer &&
          draft.kind == existing.kind &&
          draft.kind != EventKind.transferOut;
      if (sameShape) {
        final account = _account(draft.accountId);
        final newId = _uuid.v4();
        final at = _occurredAt(draft.date, existing.occurredAt);
        database.reviseClassified(
          eventId: existing.id,
          newEventId: newId,
          accountId: draft.accountId,
          kind: draft.kind,
          amount: Money.fromMinor(
            draft.amountMinor,
            _postCurrency(draft, account),
          ),
          occurredAt: at,
          localDate: Dates.key(draft.date),
          timezone: at.timeZoneName,
          splits: <String, int>{draft.categoryId!: draft.amountMinor},
          note: draft.note,
          now: now(),
        );
        _applyFx(newId, draft, account);
        return newId;
      }
      database.deleteEvent(existing.id, now: now());
      return _insert(draft, keepTime: existing.occurredAt);
    });
    onChanged();
    return id;
  }

  void deleteEntry(String eventId) {
    database.deleteEvent(eventId, now: now());
    onChanged();
  }

  /// Copies an ordinary entry or transfer to today.
  String duplicateEntry(EntryView entry) {
    final draft = EntryDraft(
      kind: entry.isTransfer ? EventKind.transferOut : entry.kind,
      amountMinor: entry.kind == EventKind.transferIn
          ? entry.counterAmountMinor!
          : entry.amountMinor,
      accountId: entry.kind == EventKind.transferIn
          ? entry.counterAccountId!
          : entry.accountId!,
      date: Dates.dateOnly(now()),
      categoryId: entry.categoryId,
      toAccountId: entry.kind == EventKind.transferIn
          ? entry.accountId
          : entry.counterAccountId,
      toAmountMinor: entry.kind == EventKind.transferIn
          ? entry.amountMinor
          : entry.counterAmountMinor,
      feeMinor: entry.feeMinor ?? 0,
      note: entry.note,
      currency: entry.kind == EventKind.transferIn
          ? entry.counterCurrency
          : entry.currency,
      toCurrency: !entry.isTransfer
          ? null
          : entry.kind == EventKind.transferIn
          ? entry.currency
          : entry.counterCurrency,
    );
    return addEntry(draft);
  }

  String _insert(EntryDraft draft, {DateTime? keepTime}) {
    if (draft.amountMinor <= 0) {
      throw ArgumentError('Amount must be greater than zero');
    }
    final account = _account(draft.accountId);
    final at = draft.timeOfDay != null
        ? DateTime(
            draft.date.year,
            draft.date.month,
            draft.date.day,
          ).add(draft.timeOfDay!)
        : _occurredAt(draft.date, keepTime);
    final localDate = Dates.key(draft.date);
    final id = _uuid.v4();
    final currency = _postCurrency(draft, account);
    final money = Money.fromMinor(draft.amountMinor, currency);
    switch (draft.kind) {
      case EventKind.expense:
        database.recordExpense(
          eventId: id,
          ledgerId: account.ledgerId,
          accountId: account.id,
          amount: money,
          occurredAt: at,
          localDate: localDate,
          timezone: at.timeZoneName,
          splits: <String, int>{draft.categoryId!: draft.amountMinor},
          note: draft.note,
        );
      case EventKind.income:
        database.recordIncome(
          eventId: id,
          ledgerId: account.ledgerId,
          accountId: account.id,
          amount: money,
          occurredAt: at,
          localDate: localDate,
          timezone: at.timeZoneName,
          splits: <String, int>{draft.categoryId!: draft.amountMinor},
          note: draft.note,
        );
      case EventKind.transferOut:
        final target = _account(draft.toAccountId!);
        if (account.type.isLiability || target.type.isLiability) {
          _liabilityMovement(id, account, target, draft, at, localDate);
          return id;
        }
        final toCurrency =
            draft.toCurrency ??
            (target.holds(currency) ? currency : target.currency);
        if (!target.holds(toCurrency)) {
          throw StateError('Account does not hold $toCurrency');
        }
        final received = toCurrency == currency
            ? draft.amountMinor
            : (draft.toAmountMinor ?? 0);
        if (received <= 0) {
          throw ArgumentError('Received amount must be greater than zero');
        }
        database.createTransfer(
          groupId: _uuid.v4(),
          sourceEventId: id,
          destinationEventId: _uuid.v4(),
          sourceLedgerId: account.ledgerId,
          sourceAccountId: account.id,
          sourceAmount: money,
          destinationLedgerId: target.ledgerId,
          destinationAccountId: target.id,
          destinationAmount: Money.fromMinor(received, toCurrency),
          exactRate: _rate(draft.amountMinor, currency, received, toCurrency),
          occurredAt: at,
          localDate: localDate,
          timezone: at.timeZoneName,
          feeEventId: draft.feeMinor > 0 ? _uuid.v4() : null,
          fee: draft.feeMinor > 0
              ? Money.fromMinor(draft.feeMinor, currency)
              : null,
          note: draft.note,
        );
      default:
        throw ArgumentError.value(draft.kind, 'kind');
    }
    _applyFx(id, draft, account);
    return id;
  }

  /// Money moving to or from a credit card or loan is not a plain transfer:
  /// paying a card reduces what is owed (policy F1 posting roles), so these
  /// map to the core's repayment/borrowing commands.
  void _liabilityMovement(
    String id,
    AccountView source,
    AccountView target,
    EntryDraft draft,
    DateTime at,
    String localDate,
  ) {
    final currency = _postCurrency(draft, source);
    if (source.ledgerId != target.ledgerId ||
        !target.holds(currency) ||
        (draft.toCurrency != null && draft.toCurrency != currency)) {
      throw StateError(
        'Card and loan payments must stay within one ledger and currency',
      );
    }
    if (draft.feeMinor > 0) {
      throw StateError('Fees are not supported on card or loan payments');
    }
    final money = Money.fromMinor(draft.amountMinor, currency);
    if (!source.type.isLiability && target.type == AccountType.credit) {
      database.recordCardRepayment(
        eventId: id,
        ledgerId: source.ledgerId,
        bankAccountId: source.id,
        creditAccountId: target.id,
        amount: money,
        occurredAt: at,
        localDate: localDate,
        timezone: at.timeZoneName,
      );
    } else if (!source.type.isLiability && target.type == AccountType.debt) {
      database.recordDebtMovement(
        eventId: id,
        ledgerId: source.ledgerId,
        assetAccountId: source.id,
        debtAccountId: target.id,
        amount: money,
        borrowing: false,
        occurredAt: at,
        localDate: localDate,
        timezone: at.timeZoneName,
      );
    } else if (source.type == AccountType.debt && !target.type.isLiability) {
      database.recordDebtMovement(
        eventId: id,
        ledgerId: source.ledgerId,
        assetAccountId: target.id,
        debtAccountId: source.id,
        amount: money,
        borrowing: true,
        occurredAt: at,
        localDate: localDate,
        timezone: at.timeZoneName,
      );
    } else {
      throw StateError(
        'Moving money out of a credit card is not supported yet',
      );
    }
  }

  // --- Import / restore ------------------------------------------------------

  /// Records every ready row of [plan] in one transaction, creating missing
  /// accounts and categories first. Any failure rolls the whole import back.
  /// Returns the import batch id.
  String commitImport(ImportPlan plan, {required String fallbackCategoryName}) {
    final at = now();
    final ledgerId = plan.ledger.id;
    final batchId = _uuid.v4();
    database.transaction(() {
      database.createImportBatch(
        id: batchId,
        ledgerId: ledgerId,
        fileName: plan.source.fileName,
        fileSha256: plan.source.sha256,
        format: plan.source.format,
        rowCount: plan.rows.length,
        now: at,
      );
      final accounts = <String, String>{
        for (final account in database.listAccounts(ledgerId))
          account.name.trim().toLowerCase(): account.id,
      };
      for (final account in plan.newAccounts) {
        final key = account.name.trim().toLowerCase();
        if (accounts.containsKey(key)) continue;
        final id = _uuid.v4();
        database.createAccount(
          id: id,
          ledgerId: ledgerId,
          name: account.name.trim(),
          type: account.type,
          currency: account.currency,
          extraCurrencies: account.extraCurrencies,
          openingBalanceMinor: 0,
          openingDate: at,
          now: at,
        );
        accounts[key] = id;
      }
      // Existing accounts gain the currencies their imported rows use.
      for (final addition in plan.addedCurrencies) {
        final account = addition.account;
        database.setAccountCurrencies(
          account.id,
          currency: account.currency,
          extraCurrencies: <String>[
            ...account.extraCurrencies,
            ...addition.currencies,
          ],
          now: at,
        );
      }
      final categories = <EventKind, Map<String, CategoryView>>{
        for (final kind in const <EventKind>[
          EventKind.expense,
          EventKind.income,
        ])
          kind: <String, CategoryView>{
            for (final category in database.listCategories(ledgerId, kind))
              category.name.trim().toLowerCase(): category,
          },
      };
      String createCategory(String name, EventKind kind, {String? parentId}) {
        final id = _uuid.v4();
        database.createCategory(
          id: id,
          ledgerId: ledgerId,
          name: name.trim(),
          type: kind,
          parentId: parentId,
          icon: 'other',
          // Rotate through the palette so new categories stay distinguishable.
          color: CategoryPalette
              .colors[categories[kind]!.length % CategoryPalette.colors.length],
          sortOrder: categories[kind]!.length,
          now: at,
        );
        categories[kind] = <String, CategoryView>{
          for (final category in database.listCategories(ledgerId, kind))
            category.name.trim().toLowerCase(): category,
        };
        return id;
      }

      String categoryId(EventKind kind, String? name, String? parentName) {
        if (name == null) {
          final existing = categories[kind]!.values
              .where((category) => category.icon == 'other')
              .firstOrNull;
          if (existing != null) return existing.id;
          final fallback =
              categories[kind]![fallbackCategoryName.toLowerCase()];
          return fallback?.id ?? createCategory(fallbackCategoryName, kind);
        }
        final existing = categories[kind]![name.trim().toLowerCase()];
        if (existing != null) return existing.id;
        String? parentId;
        if (parentName != null &&
            parentName.trim().toLowerCase() != name.trim().toLowerCase()) {
          final parent = categories[kind]![parentName.trim().toLowerCase()];
          parentId = parent == null
              ? createCategory(parentName, kind)
              : (parent.parentId ?? parent.id);
        }
        return createCategory(name, kind, parentId: parentId);
      }

      var imported = 0;
      for (final row in plan.rows) {
        if (row.status != RowStatus.ready) continue;
        final entry = row.entry!;
        final draft = EntryDraft(
          kind: entry.kind,
          amountMinor: entry.amountMinor,
          accountId: accounts[entry.accountKey]!,
          date: entry.date,
          timeOfDay: entry.timeOfDay,
          categoryId: entry.kind == EventKind.transferOut
              ? null
              : categoryId(
                  entry.kind,
                  entry.categoryName,
                  entry.parentCategoryName,
                ),
          toAccountId: entry.toAccountKey == null
              ? null
              : accounts[entry.toAccountKey!],
          toAmountMinor: entry.toAmountMinor,
          feeMinor: entry.feeMinor,
          note: entry.note,
          currency: entry.currency,
        );
        final id = _insert(draft);
        database.markImported(
          id,
          provider: entry.provider,
          sourceId: entry.sourceId,
          batchId: batchId,
        );
        imported++;
      }
      database.finishImportBatch(
        batchId,
        imported: imported,
        skipped: plan.rows.length - imported,
      );
    });
    onChanged();
    return batchId;
  }

  /// Removes everything an import added. Throws [ImportUndoConflict] when
  /// imported entries were edited or linked afterwards.
  void undoImport(String batchId) {
    database.undoImportBatch(batchId, now: now());
    onChanged();
  }

  /// Replaces all data with a full backup (validated first; atomic).
  void restoreBackup(String json) {
    database.replaceWithSnapshotJson(json);
    onChanged();
  }

  /// Stores the typed amount, rate and base amount of an ordinary entry
  /// recorded in a currency other than its account's.
  void _applyFx(String eventId, EntryDraft draft, AccountView account) {
    final entered = draft.enteredCurrency;
    if (draft.kind == EventKind.transferOut ||
        entered == null ||
        entered == _postCurrency(draft, account) ||
        draft.enteredMinor == null) {
      return;
    }
    final base = database
        .listLedgers()
        .firstWhere((ledger) => ledger.id == account.ledgerId)
        .baseCurrency;
    database.setEventFx(
      eventId,
      enteredMinor: draft.enteredMinor,
      enteredCurrency: entered,
      rate: draft.fxRate,
      baseMinor: entered == base ? draft.enteredMinor : null,
      pending: draft.fxPending,
    );
  }

  /// The account currency a draft posts in; it must be one the account holds.
  static String _postCurrency(EntryDraft draft, AccountView account) {
    final currency = draft.currency ?? account.currency;
    if (!account.holds(currency)) {
      throw StateError('Account does not hold $currency');
    }
    return currency;
  }

  AccountView _account(String id) {
    for (final ledger in database.listLedgers()) {
      for (final account in database.listAccounts(ledger.id)) {
        if (account.id == id) return account;
      }
    }
    throw StateError('Unknown or archived account');
  }

  /// Keeps the original time of day when only the date changes; new entries
  /// dated today use the current time, other days use noon local time so the
  /// UTC timestamp cannot cross into a neighbouring date.
  DateTime _occurredAt(DateTime date, DateTime? keep) {
    final current = now();
    if (keep != null) {
      final local = keep.toLocal();
      return DateTime(
        date.year,
        date.month,
        date.day,
        local.hour,
        local.minute,
        local.second,
      );
    }
    if (Dates.sameDay(date, current)) return current;
    return DateTime(date.year, date.month, date.day, 12);
  }

  /// Agreed rate (destination per source unit), truncated to 10 places; the
  /// two stored amounts remain authoritative.
  static String _rate(int fromMinor, String from, int toMinor, String to) {
    final numerator =
        BigInt.from(toMinor) *
        BigInt.from(10).pow(CurrencyExponent.of(from) + 10);
    final denominator =
        BigInt.from(fromMinor) * BigInt.from(10).pow(CurrencyExponent.of(to));
    final scaled = ExactDecimal.roundHalfEven(numerator, denominator);
    final digits = scaled.toString().padLeft(11, '0');
    final whole = digits.substring(0, digits.length - 10);
    final fraction = digits
        .substring(digits.length - 10)
        .replaceFirst(RegExp(r'0+$'), '');
    final rate = fraction.isEmpty ? whole : '$whole.$fraction';
    return rate == '0' ? '0.0000000001' : rate;
  }
}
