import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/features/transactions/entry_detail_sheet.dart';
import 'package:accounting_app/features/home/ledger_switcher.dart';
import 'package:accounting_app/shared/charts.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  DateTime _month = Dates.monthStart(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = ref.watch(currentLedgerProvider)!;
    final books = ref.watch(booksProvider);
    final hide = ref.watch(settingsProvider.select((s) => s.hideAmounts));
    final byCurrency =
        ledger.isMultiCurrency &&
        ref.watch(settingsProvider.select((s) => s.homeByCurrency));
    final range = DateRange.month(_month);
    final ids = <String>[ledger.id];
    final totals = books.periodTotals(
      ledgerIds: ids,
      currency: ledger.baseCurrency,
      fromDate: range.fromKey,
      toDate: range.toKey,
    );
    final days = books.dailyTotals(
      ledgerIds: ids,
      currency: ledger.baseCurrency,
      fromDate: range.fromKey,
      toDate: range.toKey,
    );
    final entries = books.listEntries(
      ledgerIds: ids,
      fromDate: range.fromKey,
      toDate: range.toKey,
      limit: 40,
    );
    final now = DateTime.now();
    final isCurrentMonth = range.contains(now);
    final isFuture = range.start.isAfter(now);
    // Daily average over elapsed calendar days (documented default).
    final elapsed = isCurrentMonth ? now.day : (isFuture ? 0 : range.days);
    final dailyAverage = elapsed == 0 ? 0 : totals.expenseMinor ~/ elapsed;
    final perDay = List<int>.filled(range.days, 0);
    for (final day in days) {
      final index = Dates.parse(day.localDate).day - 1;
      perDay[index] = day.expenseMinor < 0 ? 0 : day.expenseMinor;
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: <Widget>[
            SliverAppBar(
              floating: true,
              titleSpacing: 8,
              title: const LedgerSwitcher(),
              actions: <Widget>[
                IconButton(
                  tooltip: l10n.hideAmounts,
                  onPressed: () =>
                      ref.read(settingsProvider.notifier).setHideAmounts(!hide),
                  icon: Icon(
                    hide
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                  ),
                ),
                IconButton(
                  key: const Key('open-search'),
                  tooltip: l10n.searchHint,
                  onPressed: () => context.push('/transactions'),
                  icon: const Icon(Icons.search_rounded),
                ),
                const SizedBox(width: 4),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: _HeroCard(
                  month: _month,
                  currency: ledger.baseCurrency,
                  totals: totals,
                  dailyAverage: dailyAverage,
                  perDay: perDay,
                  todayIndex: isCurrentMonth ? now.day - 1 : null,
                  multiCurrency: ledger.isMultiCurrency,
                  byCurrency: byCurrency
                      ? books.currencyTotals(
                          ledgerIds: ids,
                          fromDate: range.fromKey,
                          toDate: range.toKey,
                        )
                      : null,
                  onToggleByCurrency: (value) => ref
                      .read(settingsProvider.notifier)
                      .setHomeByCurrency(value),
                  onPrevious: () =>
                      setState(() => _month = Dates.addMonths(_month, -1)),
                  onNext: () =>
                      setState(() => _month = Dates.addMonths(_month, 1)),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 8, 8),
                child: Row(
                  children: <Widget>[
                    Text(
                      l10n.recent,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => context.push(
                        '/transactions?month=${Dates.key(_month)}',
                      ),
                      child: Text(l10n.seeAll),
                    ),
                  ],
                ),
              ),
            ),
            if (entries.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  title: l10n.noEntriesTitle,
                  body: l10n.noEntriesBody,
                ),
              )
            else
              EntryGroupsSliver(
                entries: entries,
                currency: ledger.baseCurrency,
                onTap: (entry) => showEntryDetail(context, entry),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.month,
    required this.currency,
    required this.totals,
    required this.dailyAverage,
    required this.perDay,
    required this.todayIndex,
    required this.onPrevious,
    required this.onNext,
    this.multiCurrency = false,
    this.byCurrency,
    this.onToggleByCurrency,
  });

  /// Offer the "by currency" switch (ledger has secondary currencies).
  final bool multiCurrency;

  /// Per-currency totals when the switch is on.
  final List<CurrencyTotal>? byCurrency;
  final ValueChanged<bool>? onToggleByCurrency;
  final DateTime month;
  final String currency;
  final PeriodTotals totals;
  final int dailyAverage;
  final List<int> perDay;
  final int? todayIndex;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    const onHero = Color(0xFFF4EFE3);
    final mutedHero = onHero.withValues(alpha: 0.62);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette.heroGradient,
        ),
        border: Border.all(color: palette.gold.withValues(alpha: 0.22)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: Theme(
        data: theme.copyWith(
          iconTheme: const IconThemeData(color: onHero),
          iconButtonTheme: IconButtonThemeData(
            style: IconButton.styleFrom(foregroundColor: onHero),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  l10n.expense,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: palette.gold,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: PeriodSwitcher(
                      dense: true,
                      color: onHero,
                      label: monthLabel(context, month),
                      onPrevious: onPrevious,
                      onNext: onNext,
                    ),
                  ),
                ),
              ],
            ),
            Amount(
              totals.expenseMinor,
              currency,
              key: const Key('home-month-expense'),
              color: onHero,
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                _HeroStat(
                  label: l10n.income,
                  labelColor: mutedHero,
                  child: Amount(
                    totals.incomeMinor,
                    currency,
                    color: onHero,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                _HeroStat(
                  label: l10n.net,
                  labelColor: mutedHero,
                  child: Amount(
                    totals.netMinor,
                    currency,
                    key: const Key('home-month-net'),
                    signed: true,
                    color: totals.netMinor < 0 ? palette.expense : onHero,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                _HeroStat(
                  label: l10n.dailyAverage,
                  labelColor: mutedHero,
                  child: Amount(
                    dailyAverage,
                    currency,
                    color: onHero,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            if (byCurrency case final rows?) ...<Widget>[
              const SizedBox(height: 14),
              _CurrencyBreakdown(
                rows: rows,
                textColor: onHero,
                mutedColor: mutedHero,
              ),
            ] else ...<Widget>[
              const SizedBox(height: 16),
              SparkBars(
                values: perDay,
                color: palette.gold,
                highlightIndex: todayIndex,
              ),
            ],
            if (multiCurrency)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const Key('home-by-currency'),
                  style: TextButton.styleFrom(
                    foregroundColor: byCurrency != null
                        ? palette.gold
                        : mutedHero,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => onToggleByCurrency?.call(byCurrency == null),
                  icon: Icon(
                    byCurrency != null
                        ? Icons.toggle_on_rounded
                        : Icons.toggle_off_rounded,
                    size: 26,
                  ),
                  label: Text(l10n.byCurrency),
                ),
              ),
            if (totals.otherCurrencyCount > 0) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                l10n.otherCurrencyNote(totals.otherCurrencyCount),
                style: theme.textTheme.bodySmall?.copyWith(color: mutedHero),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.child,
    required this.labelColor,
  });

  final String label;
  final Widget child;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: labelColor),
          ),
          const SizedBox(height: 2),
          child,
        ],
      ),
    );
  }
}

/// Income and expense per currency as typed, each in its own currency.
class _CurrencyBreakdown extends StatelessWidget {
  const _CurrencyBreakdown({
    required this.rows,
    required this.textColor,
    required this.mutedColor,
  });

  final List<CurrencyTotal> rows;
  final Color textColor;
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    if (rows.isEmpty) {
      return Text(
        l10n.noEntriesTitle,
        style: theme.textTheme.bodySmall?.copyWith(color: mutedColor),
      );
    }
    final head = theme.textTheme.labelSmall?.copyWith(color: mutedColor);
    final cell = theme.textTheme.bodyMedium?.copyWith(color: textColor);
    return Table(
      key: const Key('home-currency-breakdown'),
      columnWidths: const <int, TableColumnWidth>{
        0: FixedColumnWidth(52),
        1: FlexColumnWidth(),
        2: FlexColumnWidth(),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: <TableRow>[
        TableRow(
          children: <Widget>[
            const SizedBox(),
            Text(l10n.expense, style: head, textAlign: TextAlign.right),
            Text(l10n.income, style: head, textAlign: TextAlign.right),
          ],
        ),
        for (final row in rows)
          TableRow(
            key: ValueKey<String>('currency-row-${row.currency}'),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  row.currency,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: palette.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Amount(
                  row.expenseMinor,
                  row.currency,
                  color: textColor,
                  style: cell,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Amount(
                  row.incomeMinor,
                  row.currency,
                  color: textColor,
                  style: cell,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
