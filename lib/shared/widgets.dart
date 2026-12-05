import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/l10n/app_localizations.dart';
import 'package:accounting_app/shared/category_style.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:accounting_app/shared/money_format.dart';
import 'package:accounting_app/shared/select_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  bool get isChinese => l10n.localeName.startsWith('zh');

  /// Resolved app locale (`en` or `zh`) for intl date/number patterns.
  String get localeName => l10n.localeName;
}

/// Formats money, honouring the "hide amounts" privacy setting.
class Amount extends ConsumerWidget {
  const Amount(
    this.minor,
    this.currency, {
    this.signed = false,
    this.style,
    this.color,
    this.compact = false,
    this.symbol = true,
    super.key,
  });

  final int minor;
  final String currency;
  final bool signed;
  final TextStyle? style;
  final Color? color;
  final bool compact;

  /// Whether to prefix the currency symbol (ignored when [compact]).
  final bool symbol;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(settingsProvider.select((s) => s.hideAmounts));
    final text = hidden
        ? '••••'
        : compact
        ? MoneyFormat.compact(minor, currency, chinese: context.isChinese)
        : MoneyFormat.format(minor, currency, signed: signed, symbol: symbol);
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.fade,
      softWrap: false,
      style: (style ?? DefaultTextStyle.of(context).style).copyWith(
        color: color,
        fontFeatures: tabularFigures,
      ),
    );
  }
}

/// An account's balance. A multi-currency account shows an approximate
/// total in its main currency, then (with [breakdown]) each currency's own
/// balance.
class AccountBalance extends ConsumerWidget {
  const AccountBalance(
    this.account, {
    this.style,
    this.amountKey,
    this.alignEnd = true,
    this.breakdown = true,
    super.key,
  });

  final AccountView account;
  final TextStyle? style;
  final Key? amountKey;
  final bool alignEnd;

  /// Lists each currency's balance under the total.
  final bool breakdown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Liabilities are displayed as negative amounts owed.
    int shown(int minor) => account.type.isLiability ? -minor : minor;
    if (account.balances.keys.every((code) => code == account.currency)) {
      return Amount(
        shown(account.balanceMinor),
        account.currency,
        key: amountKey,
        style: style,
      );
    }
    final approx = ref.watch(
      approxTotalProvider(approxTotalKey(account.currency, account.balances)),
    );
    final total = switch (approx) {
      AsyncData(:final value) => value,
      _ => null,
    };
    // Shrinks rather than overflowing when the total is long.
    final headline = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (total != null) Text('≈ ', style: style),
          Amount(
            shown(total ?? account.balanceMinor),
            account.currency,
            key: amountKey,
            style: style,
          ),
        ],
      ),
    );
    if (!breakdown) return headline;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: <Widget>[
        headline,
        AccountCurrencyBalances(account, showZero: true),
      ],
    );
  }
}

/// The balances of a multi-currency account on one wrapping line.
class AccountCurrencyBalances extends StatelessWidget {
  const AccountCurrencyBalances(
    this.account, {
    this.showZero = false,
    super.key,
  });

  final AccountView account;
  final bool showZero;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Palette.of(context).muted);
    return Wrap(
      spacing: 10,
      children: <Widget>[
        for (final entry in account.balances.entries)
          if (showZero || entry.value != 0)
            Amount(
              account.type.isLiability ? -entry.value : entry.value,
              entry.key,
              key: Key('balance-${account.name}-${entry.key}'),
              style: style,
            ),
      ],
    );
  }
}

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({
    required this.icon,
    this.color,
    this.size = 40,
    this.selected = false,
    super.key,
  });

  final IconData icon;
  final Color? color;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tint = color ?? palette.muted;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected ? tint : tint.withValues(alpha: 0.16),
        shape: BoxShape.circle,
        border: selected ? Border.all(color: palette.gold, width: 2) : null,
      ),
      child: Icon(
        icon,
        size: size * 0.5,
        color: selected ? Colors.white : tint,
      ),
    );
  }
}

String kindLabel(AppLocalizations l10n, EventKind kind) => switch (kind) {
  EventKind.expense => l10n.expense,
  EventKind.income => l10n.income,
  EventKind.transferOut || EventKind.transferIn => l10n.transfer,
  EventKind.transferFee => l10n.fee,
  EventKind.refund => l10n.refund,
  EventKind.reimbursement => l10n.reimbursement,
  EventKind.cardRepayment => l10n.cardRepayment,
  EventKind.debtBorrowing => l10n.debtBorrowing,
  EventKind.debtRepayment => l10n.debtRepayment,
  EventKind.adjustment || EventKind.reversal => l10n.adjustment,
};

String accountTypeLabel(AppLocalizations l10n, AccountType type) =>
    switch (type) {
      AccountType.cash => l10n.typeCash,
      AccountType.bank => l10n.typeBank,
      AccountType.debit => l10n.typeDebit,
      AccountType.credit => l10n.typeCredit,
      AccountType.eWallet => l10n.typeEWallet,
      AccountType.storedValue => l10n.typeStoredValue,
      AccountType.debt => l10n.typeDebt,
    };

/// "Today", "Yesterday" or a localized date with weekday.
String dayLabel(BuildContext context, String localDate) {
  final day = Dates.parse(localDate);
  final today = Dates.dateOnly(DateTime.now());
  if (day == today) return context.l10n.today;
  if (day == today.subtract(const Duration(days: 1))) {
    return context.l10n.yesterday;
  }
  final pattern = day.year == today.year ? DateFormat.MMMEd : DateFormat.yMMMEd;
  return pattern(context.localeName).format(day);
}

class EntryTile extends StatelessWidget {
  const EntryTile({
    required this.entry,
    this.onTap,
    this.baseCurrency,
    super.key,
  });

  final EntryView entry;

  /// Ledger base currency: ordinary entries show their base amount, with
  /// the amount as typed underneath when it was another currency.
  final String? baseCurrency;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final IconData icon;
    final Color color;
    final String title;
    final String subtitle;
    if (entry.isMovement) {
      icon = entry.isTransfer
          ? Icons.swap_horiz_rounded
          : Icons.credit_score_rounded;
      color = palette.transfer;
      title = entry.note ?? kindLabel(l10n, entry.kind);
      final (from, to) = entry.movementEnds;
      subtitle = '${from ?? ''} → ${to ?? ''}';
    } else if (entry.categoryName != null) {
      icon = CategoryIcons.of(entry.categoryIcon);
      color = CategoryPalette.of(entry.categoryColor);
      title = entry.categoryName!;
      subtitle = <String?>[
        entry.note,
        entry.accountName,
      ].whereType<String>().join(' · ');
    } else {
      icon = switch (entry.kind) {
        EventKind.adjustment => Icons.tune_rounded,
        EventKind.refund => Icons.undo_rounded,
        _ => Icons.receipt_long_rounded,
      };
      color = palette.muted;
      title = kindLabel(l10n, entry.kind);
      subtitle = <String?>[
        entry.note,
        entry.accountName,
      ].whereType<String>().join(' · ');
    }
    // Ordinary entries show the base amount; the typed (or account)
    // amount in another currency appears underneath.
    final base = baseCurrency;
    final showBase =
        base != null &&
        !entry.isMovement &&
        entry.currency != base &&
        entry.baseAmountMinor != null;
    final shownMinor = showBase ? entry.baseAmountMinor! : entry.amountMinor;
    final shownCurrency = showBase ? base : entry.currency;
    final String? original = entry.enteredCurrency != null
        ? MoneyFormat.format(entry.enteredAmountMinor!, entry.enteredCurrency!)
        : showBase
        ? MoneyFormat.format(entry.amountMinor, entry.currency)
        : null;
    final amountColor = switch (entry.direction) {
      > 0 => palette.income,
      < 0 => theme.colorScheme.onSurface,
      _ => palette.transfer,
    };
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: <Widget>[
            CategoryAvatar(icon: icon, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Amount(
                  entry.direction < 0 ? -shownMinor : shownMinor,
                  shownCurrency,
                  signed: entry.direction > 0,
                  color: amountColor,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (original != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (entry.fxPending)
                        Padding(
                          padding: const EdgeInsets.only(right: 3),
                          child: Icon(
                            Icons.schedule_rounded,
                            size: 12,
                            color: palette.gold,
                          ),
                        ),
                      Text(
                        original,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  )
                else if (entry.feeMinor != null)
                  Text(
                    l10n.feeAmount(
                      MoneyFormat.format(entry.feeMinor!, entry.currency),
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: palette.muted,
                    ),
                  )
                else if (entry.isTransfer &&
                    entry.counterCurrency != null &&
                    entry.counterCurrency != entry.currency)
                  Text(
                    MoneyFormat.format(
                      entry.counterAmountMinor!,
                      entry.counterCurrency!,
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: palette.muted,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Date-grouped entries as slivers, each day headed by its label and totals.
class EntryGroupsSliver extends StatelessWidget {
  const EntryGroupsSliver({
    required this.entries,
    required this.onTap,
    this.currency,
    this.ownCurrency = false,
    super.key,
  });

  final List<EntryView> entries;
  final void Function(EntryView entry) onTap;

  /// The ledger's main currency: rows show amounts converted into it and
  /// day totals add them up. Without it, rows show their own amounts.
  final String? currency;

  /// Rows show the amount in the currency it was recorded in, and day totals
  /// are kept per currency (an account's own view).
  final bool ownCurrency;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<EntryView>>{};
    for (final entry in entries) {
      groups.putIfAbsent(entry.localDate, () => <EntryView>[]).add(entry);
    }
    final keys = groups.keys.toList(growable: false);
    return SliverList.builder(
      itemCount: keys.length,
      itemBuilder: (context, index) => _DayGroup(
        date: keys[index],
        entries: groups[keys[index]]!,
        currency: ownCurrency ? null : currency,
        ownCurrency: ownCurrency,
        onTap: onTap,
      ),
    );
  }
}

class _DayGroup extends StatelessWidget {
  const _DayGroup({
    required this.date,
    required this.entries,
    required this.onTap,
    this.currency,
    this.ownCurrency = false,
  });

  final String date;
  final List<EntryView> entries;
  final String? currency;
  final bool ownCurrency;
  final void Function(EntryView entry) onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    var expense = 0;
    var income = 0;
    for (final entry in entries) {
      final base = entry.baseAmountMinor;
      if (base != null && entry.kind == EventKind.expense) expense += base;
      if (base != null && entry.kind == EventKind.income) income += base;
      if (entry.feeMinor != null && entry.currency == currency) {
        expense += entry.feeMinor!;
      }
    }
    // Per-currency totals in recorded amounts.
    final expenses = <String, int>{};
    final incomes = <String, int>{};
    if (ownCurrency) {
      for (final entry in entries) {
        if (entry.kind == EventKind.expense) {
          expenses[entry.currency] =
              (expenses[entry.currency] ?? 0) + entry.amountMinor.abs();
        } else if (entry.kind == EventKind.income) {
          incomes[entry.currency] =
              (incomes[entry.currency] ?? 0) + entry.amountMinor.abs();
        }
        if (entry.feeMinor != null) {
          expenses[entry.currency] =
              (expenses[entry.currency] ?? 0) + entry.feeMinor!;
        }
      }
    }
    final muted = theme.textTheme.labelMedium?.copyWith(color: palette.muted);
    List<Widget> totals(String label, Map<String, int> byCurrency) => <Widget>[
      Text('$label ', style: muted),
      for (final (i, entry) in byCurrency.entries.indexed) ...<Widget>[
        if (i > 0) Text(' · ', style: muted),
        Amount(entry.value, entry.key, style: muted),
      ],
      const SizedBox(width: 10),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: <Widget>[
                  Text(
                    dayLabel(context, date),
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (incomes.isNotEmpty)
                    ...totals(context.l10n.income, incomes),
                  if (expenses.isNotEmpty)
                    ...totals(context.l10n.expense, expenses),
                  if (currency != null && income > 0) ...<Widget>[
                    Text('${context.l10n.income} ', style: muted),
                    Amount(income, currency!, style: muted),
                    const SizedBox(width: 10),
                  ],
                  if (currency != null && expense > 0) ...<Widget>[
                    Text('${context.l10n.expense} ', style: muted),
                    Amount(expense, currency!, style: muted),
                  ],
                ],
              ),
            ),
            for (final entry in entries)
              EntryTile(
                entry: entry,
                baseCurrency: currency,
                onTap: () => onTap(entry),
              ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    this.body,
    this.icon = Icons.receipt_long_rounded,
    super.key,
  });

  final String title;
  final String? body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: palette.goldSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 34, color: palette.gold),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (body != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: palette.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// `‹ March 2026 ›` style period navigation.
class PeriodSwitcher extends StatelessWidget {
  const PeriodSwitcher({
    required this.label,
    required this.onPrevious,
    required this.onNext,
    this.onTapLabel,
    this.dense = false,
    this.color,
    super.key,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onTapLabel;
  final bool dense;

  /// Foreground override, e.g. on the always-dark hero card.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = dense
        ? Theme.of(context).textTheme.titleSmall
        : Theme.of(context).textTheme.titleMedium;
    final localizations = MaterialLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        IconButton(
          tooltip: localizations.previousMonthTooltip,
          visualDensity: VisualDensity.compact,
          onPressed: onPrevious,
          color: color,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Flexible(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTapLabel,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: localizations.nextMonthTooltip,
          visualDensity: VisualDensity.compact,
          onPressed: onNext,
          color: color,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

/// `Mar 3 – Apr 9, 2026` for a half-open [DateRange].
String rangeLabel(BuildContext context, DateRange range) {
  final locale = context.localeName;
  final last = range.end.subtract(const Duration(days: 1));
  if (range.days <= 1) return DateFormat.yMMMd(locale).format(last);
  final start = range.start.year == last.year
      ? DateFormat.MMMd(locale).format(range.start)
      : DateFormat.yMMMd(locale).format(range.start);
  return '$start – ${DateFormat.yMMMd(locale).format(last)}';
}

String monthLabel(BuildContext context, DateTime month) =>
    DateFormat.yMMMM(context.localeName).format(month);

void showError(BuildContext context, Object error) {
  final message = switch (error) {
    StateError(:final message) => message,
    ArgumentError(:final message) => '$message',
    _ => '$error',
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(context.l10n.errorGeneric(message))));
}

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
}

/// System / English / 中文 picker. Each label is tagged with its own locale so
/// "中文" is shaped with CJK font metrics even while the UI is in English;
/// otherwise the fallback glyphs overflow the chip's line box and get clipped.
class LanguageChips extends StatelessWidget {
  const LanguageChips({
    required this.selected,
    required this.onSelected,
    this.keyPrefix = 'locale',
    super.key,
  });

  final Locale? selected;
  final ValueChanged<Locale?> onSelected;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final (locale, label) in <(Locale?, String)>[
          (null, context.l10n.languageSystem),
          (const Locale('en'), 'English'),
          (const Locale('zh'), '中文'),
        ])
          ChoiceChip(
            key: Key('$keyPrefix-${locale?.languageCode ?? 'system'}'),
            showCheckmark: false,
            labelPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 2,
            ),
            label: Text(
              label,
              locale: locale,
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: false,
                applyHeightToLastDescent: false,
              ),
            ),
            selected: selected == locale,
            onSelected: (_) => onSelected(locale),
          ),
      ],
    );
  }
}

/// Two-button confirmation; resolves to `true` only on explicit confirm.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final l10n = context.l10n;
  final palette = Palette.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('confirm-action'),
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: palette.expense,
                  foregroundColor: Colors.white,
                )
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Multi-select of the secondary currencies a ledger offers when recording.
class ExtraCurrencyChips extends StatelessWidget {
  const ExtraCurrencyChips({
    required this.base,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final String base;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final codes = <String>{
      ...MoneyFormat.common,
      ...selected,
    }.where((code) => code != base);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final code in codes)
          FilterChip(
            key: Key('extra-currency-$code'),
            label: Text('$code ${MoneyFormat.symbol(code).trim()}'),
            selected: selected.contains(code),
            onSelected: (on) => onChanged(<String>[
              for (final c in selected)
                if (c != code) c,
              if (on) code,
            ]),
          ),
        ActionChip(
          key: const Key('extra-currency-more'),
          avatar: const Icon(Icons.search_rounded, size: 18),
          label: Text(context.l10n.moreCurrencies),
          onPressed: () async {
            final picked = await showSelectSheet<String>(
              context,
              title: context.l10n.moreCurrencies,
              searchable: true,
              selected: '',
              options: currencyOptions(context, <String>[
                for (final code in MoneyFormat.all)
                  if (code != base && !selected.contains(code)) code,
              ]),
            );
            if (picked != null) onChanged(<String>[...selected, picked.$1]);
          },
        ),
      ],
    );
  }
}
