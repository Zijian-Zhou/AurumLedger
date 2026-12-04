import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:accounting_app/shared/select_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LedgersPage extends ConsumerWidget {
  const LedgersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final ledgers = ref.watch(ledgersProvider);
    final current = ref.watch(currentLedgerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ledgers)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.newLedger),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: <Widget>[
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (final ledger in ledgers)
                  ListTile(
                    leading: Icon(
                      Icons.auto_stories_rounded,
                      color: ledger.id == current?.id ? palette.gold : null,
                    ),
                    title: Text(ledger.name),
                    subtitle: Text(
                      <String>[
                        ledger.baseCurrency,
                        ...ledger.extraCurrencies,
                      ].join(' · '),
                    ),
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .selectLedger(ledger.id),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (ledger.id == current?.id)
                          Icon(Icons.check_rounded, color: palette.gold),
                        IconButton(
                          key: Key('ledger-currencies-${ledger.name}'),
                          tooltip: l10n.otherCurrencies,
                          onPressed: () => _currencies(context, ref, ledger),
                          icon: const Icon(Icons.currency_exchange_rounded),
                        ),
                        IconButton(
                          tooltip: l10n.rename,
                          onPressed: () => _rename(context, ref, ledger),
                          icon: const Icon(Icons.edit_rounded),
                        ),
                        IconButton(
                          key: Key('ledger-delete-${ledger.name}'),
                          tooltip: l10n.delete,
                          onPressed: () => _delete(context, ref, ledger),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: palette.expense,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    LedgerView ledger,
  ) async {
    final l10n = context.l10n;
    final confirmed = await confirmAction(
      context,
      title: l10n.deleteLedgerTitle,
      body: l10n.deleteLedgerBody(ledger.name),
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    ref.read(storeProvider).deleteLedger(ledger.id);
    showToast(context, l10n.ledgerDeleted);
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    LedgerView ledger,
  ) async {
    final name = await _askName(
      context,
      title: context.l10n.rename,
      initial: ledger.name,
    );
    if (name == null) return;
    ref.read(storeProvider).renameLedger(ledger.id, name);
  }

  Future<void> _currencies(
    BuildContext context,
    WidgetRef ref,
    LedgerView ledger,
  ) async {
    var selected = ledger.extraCurrencies;
    var base = ledger.baseCurrency;
    final l10n = context.l10n;
    final result = await showDialog<(String, List<String>)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(l10n.ledgerCurrencies),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                CurrencyField(
                  key: const Key('ledger-base-currency'),
                  label: l10n.baseCurrency,
                  value: base,
                  onChanged: (value) => setState(() {
                    base = value;
                    selected = <String>[
                      for (final c in selected)
                        if (c != base) c,
                    ];
                  }),
                ),
                if (base != ledger.baseCurrency) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    l10n.baseChangeNote(ledger.baseCurrency, base),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: Palette.of(context).gold),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  l10n.otherCurrencies,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.otherCurrenciesHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                ExtraCurrencyChips(
                  base: base,
                  selected: selected,
                  onChanged: (value) => setState(() => selected = value),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              key: const Key('ledger-currencies-save'),
              onPressed: () => Navigator.of(context).pop((base, selected)),
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    ref
        .read(storeProvider)
        .setLedgerCurrencies(ledger.id, result.$2, baseCurrency: result.$1);
    // Re-convert entries for a new base currency in the background.
    ref.read(fxServiceProvider).settle().ignore();
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final result = await showDialog<(String, String, List<String>)>(
      context: context,
      builder: (context) => _NewLedgerDialog(
        defaultCurrency: ref.read(currentLedgerProvider)?.baseCurrency ?? 'GBP',
      ),
    );
    if (result == null || !context.mounted) return;
    final id = ref
        .read(storeProvider)
        .createLedger(
          name: result.$1,
          currency: result.$2,
          extraCurrencies: result.$3,
          chinese: context.isChinese,
          accountName: l10n.typeCash,
          accountType: AccountType.cash,
        );
    ref.read(settingsProvider.notifier).selectLedger(id);
  }
}

Future<String?> _askName(
  BuildContext context, {
  required String title,
  String? initial,
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(labelText: context.l10n.ledgerName),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final name = controller.text.trim();
            if (name.isNotEmpty) Navigator.of(context).pop(name);
          },
          child: Text(context.l10n.save),
        ),
      ],
    ),
  );
}

class _NewLedgerDialog extends StatefulWidget {
  const _NewLedgerDialog({required this.defaultCurrency});

  final String defaultCurrency;

  @override
  State<_NewLedgerDialog> createState() => _NewLedgerDialogState();
}

class _NewLedgerDialogState extends State<_NewLedgerDialog> {
  final _name = TextEditingController();
  late String _currency = widget.defaultCurrency;
  List<String> _extra = <String>[];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.newLedger),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: l10n.ledgerName),
            ),
            const SizedBox(height: 16),
            CurrencyField(
              label: l10n.baseCurrency,
              value: _currency,
              onChanged: (value) => setState(() {
                _currency = value;
                _extra = _extra.where((c) => c != _currency).toList();
              }),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.otherCurrencies,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            ExtraCurrencyChips(
              base: _currency,
              selected: _extra,
              onChanged: (value) => setState(() => _extra = value),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final name = _name.text.trim();
            if (name.isNotEmpty) {
              Navigator.of(context).pop((name, _currency, _extra));
            }
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
