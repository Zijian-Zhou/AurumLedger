import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/shared/category_style.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:accounting_app/shared/money_format.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Opens the detail sheet for [entry]; edit/duplicate/delete live here.
Future<void> showEntryDetail(BuildContext context, EntryView entry) {
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    builder: (_) => _EntryDetail(entry: entry),
  );
}

class _EntryDetail extends ConsumerWidget {
  const _EntryDetail({required this.entry});

  final EntryView entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final baseCurrency = ref
        .watch(ledgersProvider)
        .where((l) => l.id == entry.ledgerId)
        .firstOrNull
        ?.baseCurrency;
    final color = entry.isMovement
        ? palette.transfer
        : entry.categoryName != null
        ? CategoryPalette.of(entry.categoryColor)
        : palette.muted;
    final icon = entry.isMovement
        ? Icons.swap_horiz_rounded
        : entry.categoryName != null
        ? CategoryIcons.of(entry.categoryIcon)
        : Icons.receipt_long_rounded;
    final title = entry.categoryName ?? kindLabel(l10n, entry.kind);
    final date = DateFormat.yMMMMEEEEd(context.localeName)
        .format(Dates.parse(entry.localDate));
    final time = DateFormat.Hm(context.localeName)
        .format(entry.occurredAt.toLocal());
    final outgoing = entry.kind == EventKind.transferOut;

    final rows = <(String, String)>[
      (l10n.date, '$date  $time'),
      if (entry.isMovement) ...<(String, String)>[
        (l10n.from, entry.movementEnds.$1 ?? ''),
        (l10n.to, entry.movementEnds.$2 ?? ''),
        if (entry.counterCurrency != null &&
            entry.counterCurrency != entry.currency)
          (
            l10n.received,
            outgoing
                ? MoneyFormat.format(
                    entry.counterAmountMinor!,
                    entry.counterCurrency!,
                  )
                : MoneyFormat.format(entry.amountMinor, entry.currency),
          ),
        if (entry.feeMinor != null)
          (l10n.fee, MoneyFormat.format(entry.feeMinor!, entry.currency)),
      ] else if (entry.accountName != null)
        (l10n.account, entry.accountName!),
      if (entry.parentCategoryName != null)
        (l10n.category, '${entry.parentCategoryName} · ${entry.categoryName}'),
      if (entry.enteredCurrency != null) ...<(String, String)>[
        (
          l10n.enteredAmount,
          MoneyFormat.format(entry.enteredAmountMinor!, entry.enteredCurrency!),
        ),
        (
          l10n.fxRateTitle,
          '1 ${entry.enteredCurrency} = ${entry.fxRate ?? '—'} ${entry.currency}'
              '${entry.fxPending ? ' · ${l10n.fxLastKnown}' : ''}',
        ),
      ],
      if (!entry.isMovement &&
          entry.baseAmountMinor != null &&
          baseCurrency != null &&
          baseCurrency != entry.currency)
        (
          l10n.baseAmount,
          MoneyFormat.format(entry.baseAmountMinor!, baseCurrency),
        ),
      if (entry.note != null) (l10n.note, entry.note!),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                CategoryAvatar(icon: icon, color: color, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: theme.textTheme.titleMedium),
                      Text(
                        kindLabel(l10n, entry.kind) +
                            (entry.revision > 1 ? ' · ${l10n.edited}' : ''),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Amount(
              entry.direction < 0 ? -entry.amountMinor : entry.amountMinor,
              entry.currency,
              signed: entry.direction > 0,
              color: switch (entry.direction) {
                > 0 => palette.income,
                < 0 => null,
                _ => palette.transfer,
              },
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: palette.cardHigh,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: <Widget>[
                    for (final (label, value) in rows)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            SizedBox(
                              width: 88,
                              child: Text(
                                label,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: palette.muted,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                value,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('entry-delete'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.expense,
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => _delete(context, ref),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(l10n.delete),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (entry.isEditable) ...<Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () {
                        try {
                          ref.read(storeProvider).duplicateEntry(entry);
                          showToast(context, l10n.duplicated);
                          Navigator.of(context).pop();
                        } on Object catch (error) {
                          showError(context, error);
                        }
                      },
                      icon: const Icon(Icons.content_copy_rounded),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(l10n.duplicate),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('entry-edit'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () {
                        final router = GoRouter.of(context);
                        Navigator.of(context).pop();
                        router.push('/entry?id=${entry.id}');
                      },
                      icon: const Icon(Icons.edit_rounded),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(l10n.edit),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteEntryTitle),
        content: Text(l10n.deleteEntryBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('confirm-delete'),
            style: FilledButton.styleFrom(
              backgroundColor: Palette.of(context).expense,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      ref.read(storeProvider).deleteEntry(entry.id);
      showToast(context, l10n.deleted);
      Navigator.of(context).pop();
    } on Object catch (error) {
      showError(context, error);
    }
  }
}
