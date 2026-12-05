import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/core/money/exact_money.dart';
import 'package:accounting_app/shared/category_style.dart';
import 'package:accounting_app/shared/money_format.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:accounting_app/shared/select_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Create (when [account] is null) or edit an account.
Future<void> showAccountEditor(BuildContext context, {AccountView? account}) {
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    builder: (_) => AccountEditor(account: account),
  );
}

/// Parses a user-typed decimal into exact minor units, or null if invalid.
int? parseMinor(String text, String currency) {
  final value = text.trim().replaceAll(',', '');
  if (value.isEmpty) return 0;
  try {
    final exponent = CurrencyExponent.of(currency);
    final match = RegExp(r'^-?\d+(?:\.(\d*))?$').firstMatch(value);
    if (match == null || (match.group(1)?.length ?? 0) > exponent) return null;
    return Money.parse(
      value.endsWith('.') ? '${value}0' : value,
      currency,
    ).minorUnits;
  } on Object {
    return null;
  }
}

class AccountEditor extends ConsumerStatefulWidget {
  const AccountEditor({this.account, super.key});

  final AccountView? account;

  @override
  ConsumerState<AccountEditor> createState() => _AccountEditorState();
}

class _AccountEditorState extends ConsumerState<AccountEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.account?.name);
  final _opening = TextEditingController();
  late AccountType _type = widget.account?.type ?? AccountType.bank;
  late String _currency =
      widget.account?.currency ??
      ref.read(currentLedgerProvider)?.baseCurrency ??
      'GBP';
  late List<String> _extra =
      widget.account?.extraCurrencies ?? const <String>[];

  bool get _editing => widget.account != null;

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final store = ref.read(storeProvider);
    try {
      if (_editing) {
        final account = widget.account!;
        if (_currency != account.currency ||
            !_sameSet(_extra, account.extraCurrencies)) {
          store.setAccountCurrencies(
            account.id,
            currency: _currency,
            extraCurrencies: _extra,
          );
        }
        store.updateAccount(id: account.id, name: _name.text, type: _type);
      } else {
        store.createAccount(
          ledgerId: ref.read(currentLedgerProvider)!.id,
          name: _name.text,
          type: _type,
          currency: _currency,
          extraCurrencies: _extra,
          openingBalanceMinor: parseMinor(_opening.text, _currency)!,
        );
      }
      showToast(context, context.l10n.saved);
      Navigator.of(context).pop();
    } on AccountCurrencyInUse catch (error) {
      showToast(
        context,
        context.l10n.accountCurrencyInUse(error.currencies.join(', ')),
      );
    } on Object catch (error) {
      showError(context, error);
    }
  }

  static bool _sameSet(List<String> a, List<String> b) =>
      a.toSet().containsAll(b) && b.toSet().containsAll(a);

  void _setMain(String value) => setState(() {
    final old = _currency;
    _currency = value;
    _extra = <String>[
      for (final code in _extra)
        if (code != value) code,
      // An edited account keeps its old main currency (past entries use it).
      if (_editing && old != value && !_extra.contains(old)) old,
    ];
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final original = widget.account?.currency;
    final types = AccountType.values.where(
      (type) =>
          !_editing || type.isLiability == widget.account!.type.isLiability,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  _editing ? l10n.editAccount : l10n.addAccount,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('account-name'),
                  controller: _name,
                  autofocus: !_editing,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: l10n.accountName),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? l10n.required : null,
                ),
                const SizedBox(height: 16),
                Text(l10n.accountType),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final type in types)
                      ChoiceChip(
                        avatar: Icon(accountIcon(type), size: 18),
                        showCheckmark: false,
                        label: Text(accountTypeLabel(l10n, type)),
                        selected: _type == type,
                        onSelected: (_) => setState(() => _type = type),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                CurrencyField(
                  key: const Key('account-currency'),
                  label: l10n.baseCurrency,
                  value: _currency,
                  onChanged: _setMain,
                ),
                if (original != null && original != _currency) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    l10n.accountMainChangeNote(original),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Palette.of(context).gold,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(l10n.otherCurrencies, style: theme.textTheme.labelLarge),
                const SizedBox(height: 4),
                Text(
                  l10n.accountCurrenciesHint,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                ExtraCurrencyChips(
                  base: _currency,
                  selected: _extra,
                  onChanged: (value) => setState(() => _extra = value),
                ),
                if (!_editing) ...<Widget>[
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('account-opening'),
                    controller: _opening,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]')),
                    ],
                    decoration: InputDecoration(
                      labelText: l10n.openingBalance,
                      prefixText: MoneyFormat.symbol(_currency),
                    ),
                    validator: (value) =>
                        parseMinor(value ?? '', _currency) == null
                        ? l10n.invalidExpression
                        : null,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('account-save'),
                  onPressed: _save,
                  child: Text(l10n.save),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
