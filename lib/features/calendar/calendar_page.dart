import 'dart:math' as math;

import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/features/transactions/entry_detail_sheet.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

enum _Metric { expense, income, net }

class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  static const _originPage = 1200;
  final DateTime _origin = Dates.monthStart(DateTime.now());
  late final PageController _pages = PageController(initialPage: _originPage);
  late DateTime _month = _origin;
  DateTime _selected = Dates.dateOnly(DateTime.now());
  _Metric _metric = _Metric.expense;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Calendar rows needed for [month] with Monday-first weeks.
  static int _weeksIn(DateTime month) =>
      ((month.weekday - 1) % 7 + Dates.daysInMonth(month) + 6) ~/ 7;

  DateTime _monthForPage(int page) =>
      Dates.addMonths(_origin, page - _originPage);

  void _goToMonth(int delta) => _pages.animateToPage(
    (_pages.page ?? _originPage).round() + delta,
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final ledger = ref.watch(currentLedgerProvider)!;
    final books = ref.watch(booksProvider);
    final range = DateRange.month(_month);
    final totals = books.periodTotals(
      ledgerIds: <String>[ledger.id],
      currency: ledger.baseCurrency,
      fromDate: range.fromKey,
      toDate: range.toKey,
    );
    final dayEntries = books.listEntries(
      ledgerIds: <String>[ledger.id],
      fromDate: Dates.key(_selected),
      toDate: Dates.key(_selected.add(const Duration(days: 1))),
    );
    final today = Dates.dateOnly(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: PeriodSwitcher(
          label: monthLabel(context, _month),
          onPrevious: () => _goToMonth(-1),
          onNext: () => _goToMonth(1),
        ),
        actions: <Widget>[
          if (!range.contains(today) || _selected != today)
            TextButton(
              onPressed: () {
                _pages.animateToPage(
                  _originPage,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                );
                setState(() => _selected = today);
              },
              child: Text(l10n.today),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: <Widget>[
                  _Total(
                    label: l10n.expense,
                    minor: totals.expenseMinor,
                    currency: ledger.baseCurrency,
                  ),
                  _Total(
                    label: l10n.income,
                    minor: totals.incomeMinor,
                    currency: ledger.baseCurrency,
                    color: palette.income,
                  ),
                  _Total(
                    label: l10n.net,
                    minor: totals.netMinor,
                    currency: ledger.baseCurrency,
                    signed: true,
                    color: totals.netMinor < 0 ? palette.expense : null,
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<_Metric>(
                showSelectedIcon: false,
                segments: <ButtonSegment<_Metric>>[
                  ButtonSegment(
                    value: _Metric.expense,
                    label: Text(l10n.expense),
                  ),
                  ButtonSegment(
                    value: _Metric.income,
                    label: Text(l10n.income),
                  ),
                  ButtonSegment(value: _Metric.net, label: Text(l10n.net)),
                ],
                selected: <_Metric>{_metric},
                onSelectionChanged: (value) =>
                    setState(() => _metric = value.single),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
                  child: Column(
                    children: <Widget>[
                      _WeekdayHeader(),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        height: _weeksIn(_month) * 54.0,
                        child: PageView.builder(
                          controller: _pages,
                          onPageChanged: (page) => setState(() {
                            _month = _monthForPage(page);
                            _selected = DateRange.month(_month).contains(today)
                                ? today
                                : _month;
                          }),
                          itemBuilder: (context, page) {
                            final month = _monthForPage(page);
                            final monthRange = DateRange.month(month);
                            final days = books.dailyTotals(
                              ledgerIds: <String>[ledger.id],
                              currency: ledger.baseCurrency,
                              fromDate: monthRange.fromKey,
                              toDate: monthRange.toKey,
                            );
                            return _MonthGrid(
                              month: month,
                              days: <String, DailyTotal>{
                                for (final day in days) day.localDate: day,
                              },
                              metric: _metric,
                              currency: ledger.baseCurrency,
                              selected: _selected,
                              onSelect: (day) =>
                                  setState(() => _selected = day),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      DateFormat.MMMMEEEEd(context.localeName)
                          .format(_selected),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        context.push('/entry?date=${Dates.key(_selected)}'),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(l10n.addEntry),
                  ),
                ],
              ),
            ),
          ),
          if (dayEntries.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    l10n.noEntriesOnDay,
                    style: TextStyle(color: palette.muted),
                  ),
                ),
              ),
            )
          else
            EntryGroupsSliver(
              entries: dayEntries,
              currency: ledger.baseCurrency,
              onTap: (entry) => showEntryDetail(context, entry),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({
    required this.label,
    required this.minor,
    required this.currency,
    this.color,
    this.signed = false,
  });

  final String label;
  final int minor;
  final String currency;
  final Color? color;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: Palette.of(context).muted,
            ),
          ),
          Amount(
            minor,
            currency,
            signed: signed,
            color: color,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final format = DateFormat.E(context.localeName);
    // 2024-01-01 was a Monday.
    final labels = <String>[
      for (var index = 0; index < 7; index++)
        format.format(DateTime(2024, 1, 1 + index)),
    ];
    return Row(
      children: <Widget>[
        for (final label in labels)
          Expanded(
            child: Center(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: Palette.of(context).muted),
              ),
            ),
          ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.days,
    required this.metric,
    required this.currency,
    required this.selected,
    required this.onSelect,
  });

  final DateTime month;
  final Map<String, DailyTotal> days;
  final _Metric metric;
  final String currency;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  int _value(DailyTotal? day) => switch (metric) {
    _Metric.expense => day?.expenseMinor ?? 0,
    _Metric.income => day?.incomeMinor ?? 0,
    _Metric.net => day?.netMinor ?? 0,
  };

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final leading = (month.weekday - 1) % 7;
    final count = Dates.daysInMonth(month);
    final maxAbs = days.values.fold<int>(
      0,
      (best, day) => math.max(best, _value(day).abs()),
    );
    final today = Dates.dateOnly(DateTime.now());
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisExtent: 54,
      ),
      itemCount: 42,
      itemBuilder: (context, index) {
        final dayNumber = index - leading + 1;
        if (dayNumber < 1 || dayNumber > count) return const SizedBox();
        final date = DateTime(month.year, month.month, dayNumber);
        final total = days[Dates.key(date)];
        final value = _value(total);
        final base = switch (metric) {
          _Metric.expense => palette.expense,
          _Metric.income => palette.income,
          _Metric.net => value < 0 ? palette.expense : palette.income,
        };
        final intensity = maxAbs == 0 || value == 0
            ? 0.0
            : 0.12 + 0.5 * math.sqrt(value.abs() / maxAbs);
        final isSelected = date == selected;
        final isToday = date == today;
        return Padding(
          padding: const EdgeInsets.all(2),
          child: Material(
            color: base.withValues(alpha: intensity),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: Key('day-${Dates.key(date)}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => onSelect(date),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: isSelected
                      ? Border.all(color: palette.gold, width: 1.6)
                      : isToday
                      ? Border.all(color: palette.gold.withValues(alpha: 0.4))
                      : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      '$dayNumber',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: isToday || isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isToday ? palette.gold : null,
                      ),
                    ),
                    if (value != 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        // Two decimals; large amounts shrink to fit the cell.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Amount(
                            value,
                            currency,
                            symbol: false,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                            ),
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.85,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
