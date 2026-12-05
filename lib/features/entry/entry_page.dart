import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/core/money/amount_expression.dart';
import 'package:accounting_app/core/money/exact_money.dart';
import 'package:accounting_app/data/book_store.dart';
import 'package:accounting_app/data/fx/fx_service.dart';
import 'package:accounting_app/l10n/app_localizations.dart';
import 'package:accounting_app/shared/category_style.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:accounting_app/shared/money_format.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:accounting_app/shared/select_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

enum _Field { amount, received, fee }

/// Quick entry: expense / income / transfer with a category grid and an exact
/// calculator keypad. Also used to edit an existing entry ([entryId]).
class EntryPage extends ConsumerStatefulWidget {
  const EntryPage({this.entryId, this.initialDate, super.key});

  final String? entryId;
  final DateTime? initialDate;

  @override
  ConsumerState<EntryPage> createState() => _EntryPageState();
}

class _EntryPageState extends ConsumerState<EntryPage> {
  static const _lastAccountKey = 'last_account';

  final _note = TextEditingController();
  final _noteFocus = FocusNode();
  final _keyboardFocus = FocusNode();

  EntryView? _editing;
  EventKind _kind = EventKind.expense;
  String? _categoryId;
  String? _accountId;
  String? _toAccountId;
  late DateTime _date;
  _Field _field = _Field.amount;
  bool _showFee = false;
  late AmountExpression _amount;
  late AmountExpression _received;
  late AmountExpression _fee;

  /// Currency the amount is typed in when it differs from the account's main
  /// one: recorded as is when the account holds it, else converted. Null
  /// means the account's main currency.
  String? _enteredCurrency;

  /// Currency a transfer's destination receives, when picked explicitly.
  String? _toCurrency;
  FxQuote? _quote;
  Future<FxQuote?>? _quoteFuture;
  int _quoteSeq = 0;
  bool _saving = false;

  /// Past entries matching the note being typed (new entries only).
  List<EntryView> _suggestions = const <EntryView>[];

  /// The note last filled from a suggestion; hides suggestions until edited.
  String? _reusedNote;

  @override
  void initState() {
    super.initState();
    final db = ref.read(databaseProvider);
    final accounts = ref.read(accountsProvider);
    _date = Dates.dateOnly(widget.initialDate ?? DateTime.now());
    final remembered = db.readPreferences()[_lastAccountKey];
    _accountId = accounts.any((a) => a.id == remembered)
        ? remembered
        : accounts.firstOrNull?.id;
    final currency = _currencyOf(_accountId) ?? 'GBP';
    _amount = AmountExpression.empty(currency);
    _received = AmountExpression.empty(currency);
    _fee = AmountExpression.empty(currency);

    final id = widget.entryId;
    if (id != null) {
      final entry = db.findEntry(id);
      if (entry != null) _loadForEdit(entry);
    }
    _note.addListener(_updateSuggestions);
    _noteFocus.addListener(_updateSuggestions);
  }

  void _updateSuggestions() {
    final ledger = ref.read(currentLedgerProvider);
    final text = _note.text.trim();
    final show =
        _editing == null &&
        !_isTransfer &&
        ledger != null &&
        _noteFocus.hasFocus &&
        text.isNotEmpty &&
        text != _reusedNote;
    final next = show
        ? ref
              .read(databaseProvider)
              .noteSuggestions(ledgerId: ledger.id, kind: _kind, query: text)
        : const <EntryView>[];
    if (next.isEmpty && _suggestions.isEmpty) return;
    setState(() => _suggestions = next);
  }

  /// Fills this entry from a past one: note, category and account, plus the
  /// amount when none has been typed yet. The date stays as chosen.
  void _reuse(EntryView entry) {
    HapticFeedback.selectionClick();
    final note = entry.note?.trim() ?? '';
    final accounts = ref.read(accountsProvider);
    final categories = ref.read(categoriesProvider(_kind));
    setState(() {
      _reusedNote = note;
      _suggestions = const <EntryView>[];
      if (categories.any((c) => c.id == entry.categoryId)) {
        _categoryId = entry.categoryId;
      }
      if (accounts.any((a) => a.id == entry.accountId)) {
        _accountId = entry.accountId;
      }
      _field = _Field.amount;
      if ((_amount.evaluateMinor() ?? 0) == 0) {
        final entered = entry.enteredCurrency;
        if (entered != null &&
            entry.enteredAmountMinor != null &&
            _currencyOptions.contains(entered)) {
          _enteredCurrency = entered == _currencyOf(_accountId)
              ? null
              : entered;
          _amount = AmountExpression.fromMinor(
            entry.enteredAmountMinor!.abs(),
            entered,
          );
        } else if (_currencyOptions.contains(entry.currency)) {
          _enteredCurrency = entry.currency == _currencyOf(_accountId)
              ? null
              : entry.currency;
          _amount = AmountExpression.fromMinor(
            entry.amountMinor.abs(),
            entry.currency,
          );
        }
      }
      _rebase();
    });
    _note.value = TextEditingValue(
      text: note,
      selection: TextSelection.collapsed(offset: note.length),
    );
    // Back to the keypad, so Done saves straight away.
    _keyboardFocus.requestFocus();
  }

  void _loadForEdit(EntryView entry) {
    _editing = entry;
    _date = Dates.parse(entry.localDate);
    _note.text = entry.note ?? '';
    if (entry.isTransfer) {
      final outgoing = entry.kind == EventKind.transferOut;
      _kind = EventKind.transferOut;
      _accountId = outgoing ? entry.accountId : entry.counterAccountId;
      _toAccountId = outgoing ? entry.counterAccountId : entry.accountId;
      final sourceMinor = outgoing
          ? entry.amountMinor
          : entry.counterAmountMinor!;
      final sourceCurrency = outgoing ? entry.currency : entry.counterCurrency!;
      final targetMinor = outgoing
          ? entry.counterAmountMinor!
          : entry.amountMinor;
      final targetCurrency = outgoing ? entry.counterCurrency! : entry.currency;
      _amount = AmountExpression.fromMinor(sourceMinor, sourceCurrency);
      _received = AmountExpression.fromMinor(targetMinor, targetCurrency);
      if (sourceCurrency != _currencyOf(_accountId)) {
        _enteredCurrency = sourceCurrency;
      }
      _toCurrency = targetCurrency;
      _fee = AmountExpression.fromMinor(entry.feeMinor ?? 0, sourceCurrency);
      _showFee = (entry.feeMinor ?? 0) > 0;
    } else {
      _kind = entry.kind;
      _accountId = entry.accountId;
      _categoryId = entry.categoryId;
      final entered = entry.enteredCurrency;
      if (entered != null && entry.enteredAmountMinor != null) {
        _enteredCurrency = entered;
        _amount = AmountExpression.fromMinor(
          entry.enteredAmountMinor!,
          entered,
        );
        if (entry.fxRate != null) {
          _quote = FxQuote(
            from: entered,
            to: entry.currency,
            rate: entry.fxRate!,
            effectiveDate: entry.localDate,
            stale: entry.fxPending,
          );
        }
      } else {
        _amount = AmountExpression.fromMinor(entry.amountMinor, entry.currency);
        // Recorded in one of the account's other currencies.
        if (entry.currency != _currencyOf(_accountId)) {
          _enteredCurrency = entry.currency;
        }
      }
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _noteFocus.dispose();
    _keyboardFocus.dispose();
    super.dispose();
  }

  AccountView? _accountOf(String? accountId) =>
      ref.read(allAccountsProvider).where((a) => a.id == accountId).firstOrNull;

  /// The currency the source account posts in: the typed currency when the
  /// account holds it, otherwise its main currency (the amount is then
  /// converted).
  String? get _postCurrency {
    final account = _accountOf(_accountId);
    if (account == null) return null;
    final entered = _enteredCurrency;
    return entered != null && account.holds(entered)
        ? entered
        : account.currency;
  }

  /// Currency a transfer's destination receives: the one chosen, else the
  /// source currency when the destination holds it, else its main currency.
  String? get _receiveCurrency {
    final target = _accountOf(_toAccountId);
    if (target == null) return null;
    final chosen = _toCurrency;
    if (chosen != null && target.holds(chosen)) return chosen;
    final source = _postCurrency;
    return source != null && target.holds(source) ? source : target.currency;
  }

  String? _currencyOf(String? accountId) => ref
      .read(allAccountsProvider)
      .where((a) => a.id == accountId)
      .firstOrNull
      ?.currency;

  bool get _isTransfer => _kind == EventKind.transferOut;

  /// Typed in a currency the account does not hold: converted into its
  /// main currency on save.
  bool get _foreign {
    final account = _accountOf(_accountId);
    final entered = _enteredCurrency;
    return !_isTransfer &&
        entered != null &&
        account != null &&
        !account.holds(entered);
  }

  /// Currencies offered for typing: the account's own (recorded as is) plus
  /// the ledger's (converted). Transfers move only what the account holds.
  List<String> get _currencyOptions {
    final account = _accountOf(_accountId);
    if (_isTransfer) return account?.currencies ?? const <String>[];
    final ledger = ref.read(currentLedgerProvider);
    return <String>{...?account?.currencies, ...?ledger?.currencies}.toList();
  }

  /// Fetches the rate for the current currency pair and date; a manual rate
  /// for the same pair is kept.
  void _refreshQuote() {
    final seq = ++_quoteSeq;
    if (!_foreign) {
      _quote = null;
      _quoteFuture = null;
      return;
    }
    final from = _enteredCurrency!;
    final to = _currencyOf(_accountId)!;
    final current = _quote;
    if (current != null &&
        current.manual &&
        current.from == from &&
        current.to == to) {
      return;
    }
    _quote = null;
    final future = ref
        .read(fxServiceProvider)
        .quote(from, to, _date)
        .then<FxQuote?>((quote) => quote, onError: (Object _) => null);
    _quoteFuture = future;
    future.then((quote) {
      if (!mounted || seq != _quoteSeq) return;
      setState(() {
        _quote = quote;
        _quoteFuture = null;
      });
    });
  }

  /// Keeps the typed digits when the currency's precision changes.
  static AmountExpression _reExpress(AmountExpression value, String currency) {
    if (value.currency == currency) return value;
    var minor = value.evaluateMinor() ?? 0;
    final shift =
        CurrencyExponent.of(currency) - CurrencyExponent.of(value.currency);
    for (var i = 0; i < shift; i++) {
      minor *= 10;
    }
    for (var i = 0; i < -shift; i++) {
      minor ~/= 10;
    }
    return AmountExpression.fromMinor(minor < 0 ? 0 : minor, currency);
  }

  bool get _crossCurrency {
    final from = _postCurrency;
    final to = _receiveCurrency;
    return _isTransfer && from != null && to != null && from != to;
  }

  AmountExpression get _activeExpression => switch (_field) {
    _Field.amount => _amount,
    _Field.received => _received,
    _Field.fee => _fee,
  };

  void _setActive(AmountExpression value) => setState(() {
    switch (_field) {
      case _Field.amount:
        _amount = value;
      case _Field.received:
        _received = value;
      case _Field.fee:
        _fee = value;
    }
  });

  void _press(String key) {
    HapticFeedback.selectionClick();
    final current = _activeExpression;
    if (key == '⌫') {
      _setActive(current.backspace());
    } else {
      _setActive(current.input(key));
    }
  }

  /// Re-bases expressions when the source/target account currency changes so
  /// precision limits match the new currency.
  void _rebase() {
    final source = _accountOf(_accountId);
    // Transfers move money in a currency the source account holds.
    if (_isTransfer &&
        _enteredCurrency != null &&
        !(source?.holds(_enteredCurrency!) ?? false)) {
      _enteredCurrency = null;
    }
    if (_enteredCurrency == source?.currency) _enteredCurrency = null;
    final post = _postCurrency;
    final from = _enteredCurrency ?? post;
    final to = _receiveCurrency ?? post;
    if (from != null && from != _amount.currency) {
      _amount = _reExpress(_amount, from);
    }
    if (post != null && post != _fee.currency) {
      _fee = AmountExpression.fromMinor(_fee.evaluateMinor() ?? 0, post);
    }
    if (to != null && to != _received.currency) {
      _received = AmountExpression.fromMinor(0, to);
    }
    if (!_crossCurrency && _field == _Field.received) _field = _Field.amount;
    _refreshQuote();
  }

  /// "=" collapses the active expression; otherwise saves.
  void _primaryAction() {
    final active = _activeExpression;
    if (active.hasOperator) {
      final value = active.evaluateMinor();
      if (value == null || value < 0) {
        showToast(context, context.l10n.invalidExpression);
        return;
      }
      _setActive(AmountExpression.fromMinor(value, active.currency));
      return;
    }
    _save();
  }

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    try {
      await _saveNow();
    } finally {
      _saving = false;
    }
  }

  Future<void> _saveNow() async {
    final l10n = context.l10n;
    final amount = _amount.evaluateMinor();
    if (amount == null) return showToast(context, l10n.invalidExpression);
    if (amount <= 0) return showToast(context, l10n.enterAmount);
    if (_accountId == null) return showToast(context, l10n.needAccount);
    if (!_isTransfer && _categoryId == null) {
      return showToast(context, l10n.chooseCategory);
    }
    int? received;
    if (_isTransfer) {
      if (_toAccountId == null || _toAccountId == _accountId) {
        return showToast(context, l10n.sameAccount);
      }
      if (_crossCurrency) {
        received = _received.evaluateMinor();
        if (received == null || received <= 0) {
          setState(() => _field = _Field.received);
          return showToast(context, l10n.enterReceived);
        }
      }
    }
    var accountAmount = amount;
    FxQuote? quote;
    if (_foreign) {
      quote = _quote ?? await _quoteFuture;
      if (!mounted) return;
      quote ??= await _askRate();
      if (quote == null || !mounted) return;
      setState(() => _quote = quote);
      // Policy C1: a last known rate older than seven days needs consent.
      final rateDay = DateTime.tryParse(quote.effectiveDate);
      if (quote.stale &&
          rateDay != null &&
          _date.difference(rateDay).inDays > 7) {
        final ok = await confirmAction(
          context,
          title: l10n.fxOldRateTitle,
          body: l10n.fxOldRateBody(quote.effectiveDate),
          confirmLabel: l10n.save,
        );
        if (!ok || !mounted) return;
      }
      accountAmount = quote.convert(amount);
      if (accountAmount <= 0) return showToast(context, l10n.enterAmount);
    }
    final fee = _isTransfer && _showFee ? (_fee.evaluateMinor() ?? 0) : 0;
    final draft = EntryDraft(
      kind: _kind,
      amountMinor: accountAmount,
      enteredMinor: quote == null ? null : amount,
      enteredCurrency: quote == null ? null : _enteredCurrency,
      fxRate: quote?.rate,
      fxPending: quote?.stale ?? false,
      accountId: _accountId!,
      date: _date,
      categoryId: _isTransfer ? null : _categoryId,
      toAccountId: _isTransfer ? _toAccountId : null,
      toAmountMinor: received,
      feeMinor: fee < 0 ? 0 : fee,
      note: _note.text,
      currency: _postCurrency,
      toCurrency: _isTransfer ? _receiveCurrency : null,
    );
    final store = ref.read(storeProvider);
    try {
      if (_editing != null) {
        store.updateEntry(_editing!, draft);
      } else {
        store.addEntry(draft);
      }
      ref
          .read(databaseProvider)
          .writePreference(_lastAccountKey, _accountId, now: DateTime.now());
    } on Object catch (error) {
      showError(context, error);
      return;
    }
    // Base amounts and provisional rates are settled in the background.
    if (quote != null || _postCurrency != _ledgerBase) {
      ref.read(fxServiceProvider).settle().ignore();
    }
    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.saved),
          duration: const Duration(seconds: 1),
        ),
      );
  }

  String? get _ledgerBase => ref.read(currentLedgerProvider)?.baseCurrency;

  /// Asks for a rate when none is known for this pair (first use offline),
  /// or to override the fetched one.
  Future<FxQuote?> _askRate() async {
    final from = _enteredCurrency!;
    final to = _currencyOf(_accountId)!;
    final controller = TextEditingController(text: _quote?.rate ?? '');
    final l10n = context.l10n;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.fxRateTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (_quote == null) ...<Widget>[
              Text(l10n.fxUnavailableBody),
              const SizedBox(height: 12),
            ],
            TextField(
              key: const Key('fx-rate-input'),
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                prefixText: '1 $from = ',
                suffixText: to,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('fx-rate-save'),
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return null;
    try {
      final rate = ExactDecimal.parse(result.replaceAll(',', '.'));
      if (rate.coefficient <= BigInt.zero) throw const FormatException();
      final quote = FxQuote(
        from: from,
        to: to,
        rate: rate.toString(),
        effectiveDate: Dates.key(_date),
        manual: true,
      );
      setState(() {
        _quoteSeq++;
        _quote = quote;
        _quoteFuture = null;
      });
      return quote;
    } on FormatException {
      showToast(context, l10n.invalidExpression);
      return null;
    }
  }

  Future<void> _pickCurrency() async {
    final options = _currencyOptions;
    final current = _enteredCurrency ?? _currencyOf(_accountId);
    final picked = await showSelectSheet<String>(
      context,
      title: context.l10n.currency,
      options: currencyOptions(context, options),
      selected: current ?? '',
    );
    final selected = picked?.$1;
    if (selected == null || !mounted) return;
    setState(() {
      _enteredCurrency = selected == _currencyOf(_accountId) ? null : selected;
      _rebase();
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _noteFocus.hasFocus) {
      return KeyEventResult.ignored;
    }
    final char = event.character;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace) {
      _press('⌫');
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        char == '=') {
      _primaryAction();
    } else if (char != null && RegExp(r'^[0-9.]$').hasMatch(char)) {
      _press(char);
    } else if (char == '+') {
      _press('+');
    } else if (char == '-') {
      _press('−');
    } else if (char == '*' || char == 'x') {
      _press('×');
    } else if (char == '/') {
      _press('÷');
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accounts = ref.watch(accountsProvider);
    final known = ref.watch(allAccountsProvider).any((a) => a.id == _accountId);
    if (!known) _accountId = accounts.firstOrNull?.id;
    return Focus(
      focusNode: _keyboardFocus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            icon: const Icon(Icons.close_rounded),
            onPressed: () => context.pop(),
          ),
          centerTitle: true,
          title: _KindTabs(
            value: _kind,
            lockTransfer: _editing != null && !_editing!.isTransfer,
            lockClassified: _editing != null && _editing!.isTransfer,
            onChanged: (kind) => setState(() {
              _kind = kind;
              _categoryId = null;
              _suggestions = const <EntryView>[];
              _field = _Field.amount;
              if (kind == EventKind.transferOut && _toAccountId == null) {
                // Preselect the first other account in this ledger.
                _toAccountId = accounts
                    .where((a) => a.id != _accountId)
                    .firstOrNull
                    ?.id;
              }
              _rebase();
            }),
          ),
          actions: const <Widget>[SizedBox(width: 48)],
        ),
        body: Column(
          children: <Widget>[
            Expanded(
              child: _isTransfer
                  ? _transferPanel(context)
                  : _CategoryGrid(
                      kind: _kind,
                      selectedId: _categoryId,
                      onSelected: (id) => setState(() => _categoryId = id),
                    ),
            ),
            _bottomPanel(context, l10n),
          ],
        ),
      ),
    );
  }

  Widget _bottomPanel(BuildContext context, AppLocalizations l10n) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final allAccounts = ref.watch(allAccountsProvider);
    final account = allAccounts.where((a) => a.id == _accountId).firstOrNull;
    final active = _activeExpression;
    final value = active.evaluateMinor();
    final fieldLabel = switch (_field) {
      _Field.amount => null,
      _Field.received => l10n.received,
      _Field.fee => l10n.fee,
    };
    final categories = _isTransfer
        ? const <CategoryView>[]
        : ref.watch(categoriesProvider(_kind));
    final category = categories.where((c) => c.id == _categoryId).firstOrNull;
    final parentName = categories
        .where((c) => c.id == category?.parentId)
        .firstOrNull
        ?.name;
    final showCurrency = _currencyOptions.length > 1;
    return Material(
      color: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  if (category != null)
                    Flexible(
                      child: _Pill(
                        icon: CategoryIcons.of(category.icon),
                        color: CategoryPalette.of(category.color),
                        label: parentName == null
                            ? category.name
                            : '$parentName · ${category.name}',
                      ),
                    )
                  else if (fieldLabel != null)
                    _Pill(
                      icon: Icons.edit_rounded,
                      color: palette.gold,
                      label: fieldLabel,
                    ),
                  const SizedBox(width: 12),
                  if (showCurrency) ...<Widget>[
                    _CurrencyButton(
                      code: _enteredCurrency ?? account?.currency ?? '',
                      onTap: _pickCurrency,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        AnimatedOpacity(
                          duration: const Duration(milliseconds: 150),
                          opacity: active.hasOperator ? 1 : 0,
                          child: Text(
                            active.display,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: palette.muted,
                              fontFeatures: tabularFigures,
                            ),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            value == null
                                ? '—'
                                : MoneyFormat.format(value, active.currency),
                            key: const Key('entry-amount-display'),
                            maxLines: 1,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontFeatures: tabularFigures,
                              color: switch (_kind) {
                                EventKind.income => palette.income,
                                EventKind.transferOut => palette.transfer,
                                _ => theme.colorScheme.onSurface,
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_foreign && account != null)
                _FxLine(
                  quote: _quote,
                  loading: _quote == null && _quoteFuture != null,
                  amountMinor: value,
                  target: account.currency,
                  onTap: _askRate,
                ),
              const SizedBox(height: 10),
              if (_suggestions.isNotEmpty) ...<Widget>[
                // Part of the note field, so tapping a suggestion does not
                // unfocus it (and hide the row) before the tap lands.
                TextFieldTapRegion(
                  child: _NoteSuggestions(entries: _suggestions, onTap: _reuse),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: <Widget>[
                  if (!_isTransfer) ...<Widget>[
                    _ChipButton(
                      icon: account == null
                          ? Icons.account_balance_wallet_rounded
                          : accountIcon(account.type),
                      label: account?.name ?? l10n.account,
                      onTap: () => _pickAccount(source: true),
                    ),
                    const SizedBox(width: 8),
                  ],
                  _ChipButton(
                    icon: Icons.event_rounded,
                    label: _dateLabel(context),
                    onTap: _pickDate,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: TextField(
                        key: const Key('entry-note'),
                        controller: _note,
                        focusNode: _noteFocus,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _keyboardFocus.requestFocus(),
                        style: theme.textTheme.bodyMedium,
                        decoration: InputDecoration(
                          hintText: l10n.notePlaceholder,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                          ),
                          prefixIcon: const Icon(Icons.notes_rounded, size: 18),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 36,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _Keypad(
                onKey: _press,
                onClear: () => _setActive(
                  AmountExpression.empty(_activeExpression.currency),
                ),
                primaryLabel: active.hasOperator ? '=' : l10n.done,
                onPrimary: _primaryAction,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _dateLabel(BuildContext context) {
    final today = Dates.dateOnly(DateTime.now());
    if (_date == today) return context.l10n.today;
    if (_date == today.subtract(const Duration(days: 1))) {
      return context.l10n.yesterday;
    }
    return DateFormat.MMMd(context.localeName).format(_date);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 366 * 2)),
    );
    if (picked != null) {
      setState(() {
        _date = Dates.dateOnly(picked);
        _refreshQuote();
      });
    }
  }

  Future<void> _pickAccount({required bool source}) async {
    final ledger = ref.read(currentLedgerProvider);
    final ledgers = ref.read(ledgersProvider);
    final all = ref.read(allAccountsProvider);
    final options = source
        ? all.where((a) => a.ledgerId == ledger?.id).toList()
        : all;
    final selected = await showModalBottomSheet<String>(
      useRootNavigator: true,
      context: context,
      isScrollControlled: true,
      builder: (context) => _AccountSheet(
        accounts: options,
        ledgers: ledgers,
        selectedId: source ? _accountId : _toAccountId,
        disabledId: source ? null : _accountId,
      ),
    );
    if (selected == null) return;
    setState(() {
      if (source) {
        _accountId = selected;
        if (_toAccountId == selected) _toAccountId = null;
      } else {
        _toAccountId = selected;
        _toCurrency = null;
      }
      _rebase();
    });
  }

  Future<void> _pickReceiveCurrency() async {
    final target = _accountOf(_toAccountId);
    if (target == null) return;
    final picked = await showSelectSheet<String>(
      context,
      title: context.l10n.currency,
      options: currencyOptions(context, target.currencies),
      selected: _receiveCurrency ?? '',
    );
    final selected = picked?.$1;
    if (selected == null || !mounted) return;
    setState(() {
      _toCurrency = selected;
      _rebase();
    });
  }

  Widget _transferPanel(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final all = ref.watch(allAccountsProvider);
    final ledgers = ref.watch(ledgersProvider);
    AccountView? find(String? id) => all.where((a) => a.id == id).firstOrNull;
    final from = find(_accountId);
    final to = find(_toAccountId);
    String ledgerName(AccountView? account) =>
        ledgers.where((l) => l.id == account?.ledgerId).firstOrNull?.name ?? '';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: <Widget>[
        _AccountCard(
          caption: l10n.from,
          account: from,
          ledgerName: ledgers.length > 1 ? ledgerName(from) : null,
          amount: _amount,
          currency: _postCurrency,
          active: _field == _Field.amount,
          onTapAccount: () => _pickAccount(source: true),
          onTapAmount: () => setState(() => _field = _Field.amount),
        ),
        Center(
          child: IconButton.filledTonal(
            tooltip: l10n.transfer,
            // The source must belong to the ledger in view, so only swap when
            // the destination does too.
            onPressed:
                from == null ||
                    to == null ||
                    to.ledgerId != ref.read(currentLedgerProvider)?.id
                ? null
                : () => setState(() {
                    final swap = _accountId;
                    final post = _postCurrency;
                    final received = _receiveCurrency;
                    _accountId = _toAccountId;
                    _toAccountId = swap;
                    // Keep the currencies with their accounts.
                    _enteredCurrency = received;
                    _toCurrency = post;
                    _rebase();
                  }),
            icon: const Icon(Icons.swap_vert_rounded),
          ),
        ),
        _AccountCard(
          caption: l10n.to,
          account: to,
          ledgerName: ledgers.length > 1 ? ledgerName(to) : null,
          amount: _crossCurrency ? _received : null,
          currency: _receiveCurrency,
          onTapCurrency: (to?.isMultiCurrency ?? false)
              ? _pickReceiveCurrency
              : null,
          active: _field == _Field.received,
          onTapAccount: () => _pickAccount(source: false),
          onTapAmount: _crossCurrency
              ? () => setState(() => _field = _Field.received)
              : null,
        ),
        const SizedBox(height: 12),
        Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: _field == _Field.fee ? palette.gold : Colors.transparent,
              width: 1.4,
            ),
          ),
          child: ListTile(
            key: const Key('transfer-fee'),
            leading: Icon(Icons.receipt_rounded, color: palette.muted),
            title: Text(l10n.fee),
            subtitle: _showFee
                ? Text(
                    MoneyFormat.format(
                      _fee.evaluateMinor() ?? 0,
                      _fee.currency,
                    ),
                  )
                : null,
            onTap: () => setState(() {
              _showFee = true;
              _field = _Field.fee;
            }),
            trailing: Switch(
              value: _showFee,
              onChanged: (value) => setState(() {
                _showFee = value;
                _field = value ? _Field.fee : _Field.amount;
              }),
            ),
          ),
        ),
      ],
    );
  }
}

class _KindTabs extends StatelessWidget {
  const _KindTabs({
    required this.value,
    required this.onChanged,
    this.lockTransfer = false,
    this.lockClassified = false,
  });

  final EventKind value;
  final ValueChanged<EventKind> onChanged;
  final bool lockTransfer;
  final bool lockClassified;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final items = <(EventKind, String, bool)>[
      (EventKind.expense, l10n.expense, !lockClassified),
      (EventKind.income, l10n.income, !lockClassified),
      (EventKind.transferOut, l10n.transfer, !lockTransfer),
    ];
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: palette.cardHigh,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (kind, label, enabled) in items)
              GestureDetector(
                key: Key('kind-${kind.value}'),
                onTap: enabled && kind != value ? () => onChanged(kind) : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: kind == value ? palette.gold : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: kind == value
                          ? Theme.of(context).colorScheme.onPrimary
                          : enabled
                          ? Theme.of(context).colorScheme.onSurface
                          : palette.muted.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoryGrid extends ConsumerWidget {
  const _CategoryGrid({
    required this.kind,
    required this.selectedId,
    required this.onSelected,
  });

  final EventKind kind;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(categoriesProvider(kind));
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final ids = all.map((c) => c.id).toSet();
    bool topLevel(CategoryView c) =>
        c.parentId == null || !ids.contains(c.parentId);
    final categories = all.where(topLevel).toList();
    final selected = all.where((c) => c.id == selectedId).firstOrNull;
    // The top-level category whose subcategories are offered.
    final group = selected == null
        ? null
        : topLevel(selected)
        ? selected
        : all.firstWhere((c) => c.id == selected.parentId);
    final children = group == null
        ? const <CategoryView>[]
        : all.where((c) => c.parentId == group.id).toList();
    final grid = LayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.maxWidth / 76).floor().clamp(4, 8);
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: 84,
          ),
          itemCount: categories.length + 1,
          itemBuilder: (context, index) {
            if (index == categories.length) {
              return _GridTile(
                key: const Key('category-manage'),
                label: context.l10n.manage,
                onTap: () => context.push('/categories?kind=${kind.value}'),
                avatar: CategoryAvatar(
                  icon: Icons.tune_rounded,
                  color: palette.muted,
                  size: 46,
                ),
                style: theme.textTheme.labelMedium,
              );
            }
            final category = categories[index];
            final isSelected = category.id == group?.id;
            final hasChildren = all.any((c) => c.parentId == category.id);
            return _GridTile(
              key: Key('category-${category.name}'),
              label: category.name,
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(category.id);
              },
              avatar: Badge(
                isLabelVisible: hasChildren,
                smallSize: 8,
                backgroundColor: palette.gold,
                child: CategoryAvatar(
                  icon: CategoryIcons.of(category.icon),
                  color: CategoryPalette.of(
                    category.color,
                    fallbackIndex: index,
                  ),
                  size: 46,
                  selected: isSelected,
                ),
              ),
              style: theme.textTheme.labelMedium?.copyWith(
                color: isSelected ? palette.gold : null,
                fontWeight: isSelected ? FontWeight.w700 : null,
              ),
            );
          },
        );
      },
    );
    return Column(
      children: <Widget>[
        Expanded(child: grid),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.bottomCenter,
          child: children.isEmpty
              ? const SizedBox(width: double.infinity)
              : SizedBox(
                  height: 52,
                  child: ListView(
                    key: const Key('subcategory-strip'),
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    children: <Widget>[
                      for (final option in <CategoryView>[group!, ...children])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            key: Key('subcategory-${option.name}'),
                            showCheckmark: false,
                            avatar: option == group
                                ? null
                                : Icon(CategoryIcons.of(option.icon), size: 16),
                            label: Text(
                              option == group
                                  ? context.l10n.wholeCategory(group.name)
                                  : option.name,
                            ),
                            selected: option.id == selectedId,
                            onSelected: (_) {
                              HapticFeedback.selectionClick();
                              onSelected(option.id);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// Shows the typing currency; opens the currency picker.
class _CurrencyButton extends StatelessWidget {
  const _CurrencyButton({
    required this.code,
    required this.onTap,
    this.buttonKey = const Key('entry-currency'),
  });

  final String code;
  final VoidCallback onTap;
  final Key buttonKey;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Material(
      color: palette.cardHigh,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                code,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Icon(Icons.arrow_drop_down_rounded, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// "≈ £7.72 · 1 USD = 0.7722 GBP" under the amount, with the rate's state.
class _FxLine extends StatelessWidget {
  const _FxLine({
    required this.quote,
    required this.loading,
    required this.amountMinor,
    required this.target,
    required this.onTap,
  });

  final FxQuote? quote;
  final bool loading;
  final int? amountMinor;
  final String target;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final quote = this.quote;
    final String text;
    Color color = palette.muted;
    if (loading) {
      text = l10n.fxLoading;
    } else if (quote == null) {
      text = l10n.fxUnavailable;
      color = palette.expense;
    } else {
      final converted = amountMinor == null
          ? '—'
          : MoneyFormat.format(quote.convert(amountMinor!), target);
      final state = quote.manual
          ? ' · ${l10n.fxManual}'
          : quote.stale
          ? ' · ${l10n.fxLastKnown}'
          : '';
      text = '≈ $converted · 1 ${quote.from} = ${quote.rate} $target$state';
      if (quote.stale) color = palette.gold;
    }
    return Align(
      alignment: Alignment.centerRight,
      child: InkWell(
        key: const Key('fx-line'),
        borderRadius: BorderRadius.circular(8),
        onTap: loading ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (loading)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: SizedBox.square(
                    dimension: 12,
                    child: CircularProgressIndicator(strokeWidth: 1.6),
                  ),
                ),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: color,
                    fontFeatures: tabularFigures,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.edit_rounded, size: 12, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _GridTile extends StatelessWidget {
  const _GridTile({
    required this.label,
    required this.onTap,
    required this.avatar,
    this.style,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final Widget avatar;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            avatar,
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onKey,
    required this.onClear,
    required this.primaryLabel,
    required this.onPrimary,
  });

  final ValueChanged<String> onKey;
  final VoidCallback onClear;
  final String primaryLabel;
  final VoidCallback onPrimary;

  static const _rows = <List<String>>[
    <String>['7', '8', '9', '÷'],
    <String>['4', '5', '6', '×'],
    <String>['1', '2', '3', '−'],
    <String>['.', '0', '⌫', '+'],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    return Column(
      children: <Widget>[
        for (final row in _rows)
          Row(
            children: <Widget>[
              for (final key in row)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: _Key(
                      label: key,
                      isOperator: AmountExpression.operators.contains(key),
                      onTap: () => onKey(key),
                      onLongPress: key == '⌫' ? onClear : null,
                    ),
                  ),
                ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.all(3),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              key: const Key('entry-save'),
              onPressed: onPrimary,
              style: FilledButton.styleFrom(
                backgroundColor: palette.gold,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              child: Text(primaryLabel),
            ),
          ),
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.isOperator,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final bool isOperator;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    return Material(
      color: isOperator ? palette.goldSoft : palette.cardHigh,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('key-$label'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: onLongPress,
        child: SizedBox(
          height: 50,
          child: Center(
            child: label == '⌫'
                ? Icon(
                    Icons.backspace_outlined,
                    size: 22,
                    semanticLabel: MaterialLocalizations.of(context)
                        .deleteButtonTooltip,
                  )
                : Text(
                    label,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: isOperator ? palette.gold : null,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.color, required this.label});

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CircleAvatar(
            radius: 12,
            backgroundColor: color,
            child: Icon(icon, size: 14, color: Colors.white),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipButton extends StatelessWidget {
  const _ChipButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Material(
      color: palette.cardHigh,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 40,
          constraints: const BoxConstraints(maxWidth: 140),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 18, color: palette.gold),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.caption,
    required this.account,
    required this.amount,
    required this.active,
    required this.onTapAccount,
    required this.onTapAmount,
    this.ledgerName,
    this.currency,
    this.onTapCurrency,
  });

  final String caption;
  final AccountView? account;

  /// The account currency this side of the transfer uses.
  final String? currency;

  /// Picks [currency] when the account holds several.
  final VoidCallback? onTapCurrency;
  final String? ledgerName;
  final AmountExpression? amount;
  final bool active;
  final VoidCallback onTapAccount;
  final VoidCallback? onTapAmount;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final value = amount?.evaluateMinor();
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: active && amount != null ? palette.gold : Colors.transparent,
          width: 1.4,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTapAccount,
                child: Row(
                  children: <Widget>[
                    CategoryAvatar(
                      icon: account == null
                          ? Icons.add_rounded
                          : accountIcon(account!.type),
                      color: palette.transfer,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            caption,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          Text(
                            account?.name ?? context.l10n.account,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                          if (account != null)
                            Text(
                              <String>[
                                ?ledgerName,
                                MoneyFormat.format(
                                  account!.balanceIn(
                                    currency ?? account!.currency,
                                  ),
                                  currency ?? account!.currency,
                                ),
                              ].join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: palette.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (onTapCurrency != null && currency != null)
              _CurrencyButton(
                code: currency!,
                onTap: onTapCurrency!,
                buttonKey: const Key('transfer-to-currency'),
              ),
            if (amount != null)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTapAmount,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    value == null
                        ? '—'
                        : MoneyFormat.format(value, amount!.currency),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFeatures: tabularFigures,
                      color: active ? palette.gold : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AccountSheet extends StatelessWidget {
  const _AccountSheet({
    required this.accounts,
    required this.ledgers,
    required this.selectedId,
    this.disabledId,
  });

  final List<AccountView> accounts;
  final List<LedgerView> ledgers;
  final String? selectedId;
  final String? disabledId;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final grouped = <String, List<AccountView>>{};
    for (final account in accounts) {
      grouped.putIfAbsent(account.ledgerId, () => <AccountView>[]).add(account);
    }
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.9,
      builder: (context, controller) => ListView(
        controller: controller,
        children: <Widget>[
          if (accounts.isEmpty)
            EmptyState(
              title: context.l10n.noAccounts,
              icon: Icons.account_balance_wallet_rounded,
            ),
          for (final entry in grouped.entries) ...<Widget>[
            if (grouped.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Text(
                  ledgers.where((l) => l.id == entry.key).firstOrNull?.name ??
                      '',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: palette.muted),
                ),
              ),
            for (final account in entry.value)
              ListTile(
                enabled: account.id != disabledId,
                leading: Icon(accountIcon(account.type)),
                title: Text(account.name),
                // Every currency the account holds money in.
                subtitle: Text(
                  <String>[
                    for (final balance in account.balances.entries)
                      if (balance.value != 0 || balance.key == account.currency)
                        MoneyFormat.format(balance.value, balance.key),
                  ].join(' · '),
                ),
                trailing: account.id == selectedId
                    ? Icon(Icons.check_rounded, color: palette.gold)
                    : null,
                onTap: () => Navigator.of(context).pop(account.id),
              ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// A row of past entries matching the note; tapping one reuses it.
class _NoteSuggestions extends StatelessWidget {
  const _NoteSuggestions({required this.entries, required this.onTap});

  final List<EntryView> entries;
  final ValueChanged<EntryView> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        key: const Key('entry-note-suggestions'),
        scrollDirection: Axis.horizontal,
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final entry = entries[index];
          return Material(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              key: Key('note-suggestion-$index'),
              borderRadius: BorderRadius.circular(20),
              onTap: () => onTap(entry),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      CategoryIcons.of(entry.categoryIcon),
                      size: 16,
                      color: CategoryPalette.of(entry.categoryColor),
                    ),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 160),
                      child: Text(
                        entry.note ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Amount(
                      (entry.enteredAmountMinor ?? entry.amountMinor).abs(),
                      entry.enteredCurrency ?? entry.currency,
                      style: theme.textTheme.bodySmall,
                      color: palette.muted,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
