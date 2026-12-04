import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/shared/category_style.dart';
import 'package:accounting_app/shared/charts.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

enum _Period { week, month, year, custom }

/// Trend bucket size for the current range.
enum _Bucket { day, month, year }

class StatsPage extends ConsumerStatefulWidget {
  const StatsPage({super.key});

  @override
  ConsumerState<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends ConsumerState<StatsPage> {
  EventKind _kind = EventKind.expense;
  _Period _period = _Period.month;
  DateTime _anchor = Dates.dateOnly(DateTime.now());
  int? _selectedCategory;
  int? _selectedBar;
  DateRange? _custom;

  DateRange get _range => switch (_period) {
    _Period.week => DateRange.week(_anchor),
    _Period.month => DateRange.month(_anchor),
    _Period.year => DateRange.year(_anchor.year),
    _Period.custom => _custom ?? DateRange.month(_anchor),
  };

  void _shift(int delta) => setState(() {
    if (_period == _Period.custom) {
      // Move a custom range by its own length.
      final range = _range;
      final days = range.days * delta;
      _custom = DateRange(
        DateTime(range.start.year, range.start.month, range.start.day + days),
        DateTime(range.end.year, range.end.month, range.end.day + days),
      );
    } else {
      _anchor = switch (_period) {
        _Period.week => _anchor.add(Duration(days: 7 * delta)),
        _Period.month => Dates.addMonths(Dates.monthStart(_anchor), delta),
        _Period.year => DateTime(_anchor.year + delta),
        _Period.custom => _anchor,
      };
    }
    _selectedCategory = null;
    _selectedBar = null;
  });

  Future<void> _pickCustom() async {
    final current = _range;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: DateTimeRange(
        start: current.start,
        end: current.end.subtract(const Duration(days: 1)),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _period = _Period.custom;
      _custom = DateRange(
        Dates.dateOnly(picked.start),
        DateTime(picked.end.year, picked.end.month, picked.end.day + 1),
      );
      _selectedCategory = null;
      _selectedBar = null;
    });
  }

  _Bucket _bucketFor(DateRange range) {
    if (_period == _Period.year) return _Bucket.month;
    if (_period != _Period.custom || range.days <= 62) return _Bucket.day;
    final months =
        (range.end.year - range.start.year) * 12 +
        range.end.month -
        range.start.month;
    return months <= 36 ? _Bucket.month : _Bucket.year;
  }

  String _periodLabel(BuildContext context) {
    final range = _range;
    final locale = context.localeName;
    return switch (_period) {
      _Period.week =>
        '${DateFormat.MMMd(locale).format(range.start)} – ${DateFormat.MMMd(locale).format(range.end.subtract(const Duration(days: 1)))}',
      _Period.month => monthLabel(context, range.start),
      _Period.year => DateFormat.y(locale).format(range.start),
      _Period.custom => rangeLabel(context, range),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final ledger = ref.watch(currentLedgerProvider)!;
    final books = ref.watch(booksProvider);
    final range = _range;
    final ids = <String>[ledger.id];
    final currency = ledger.baseCurrency;
    final categories = books.categoryTotals(
      ledgerIds: ids,
      currency: currency,
      kind: _kind,
      fromDate: range.fromKey,
      toDate: range.toKey,
      transferFeesLabel: l10n.fee,
    );
    final totals = books.periodTotals(
      ledgerIds: ids,
      currency: currency,
      fromDate: range.fromKey,
      toDate: range.toKey,
    );
    final refunds = _kind == EventKind.expense
        ? books.refundTotal(
            ledgerIds: ids,
            currency: currency,
            fromDate: range.fromKey,
            toDate: range.toKey,
          )
        : 0;
    final total = _kind == EventKind.expense
        ? totals.expenseMinor
        : totals.incomeMinor;
    final gross = categories.fold<int>(0, (sum, c) => sum + c.totalMinor);
    final accent = _kind == EventKind.expense
        ? palette.expense
        : palette.income;

    // Trend buckets.
    final bucket = _bucketFor(range);
    final locale = context.localeName;
    final List<int> trend;
    final List<String> labels;
    if (bucket != _Bucket.day) {
      final months = books.monthlyTotals(
        ledgerIds: ids,
        currency: currency,
        fromDate: range.fromKey,
        toDate: range.toKey,
      );
      final last = range.end.subtract(const Duration(days: 1));
      trend = <int>[];
      labels = <String>[];
      if (bucket == _Bucket.month) {
        final spansYears = range.start.year != last.year;
        for (
          var month = Dates.monthStart(range.start);
          !month.isAfter(last);
          month = Dates.addMonths(month, 1)
        ) {
          trend.add(_pick(months[Dates.key(month).substring(0, 7)]));
          labels.add(
            spansYears
                ? DateFormat.yM(locale).format(month)
                : DateFormat.MMM(locale).format(month),
          );
        }
      } else {
        for (var year = range.start.year; year <= last.year; year++) {
          var sum = 0;
          for (var month = 1; month <= 12; month++) {
            sum += _pick(months['$year-${month.toString().padLeft(2, '0')}']);
          }
          trend.add(sum);
          labels.add('$year');
        }
      }
    } else {
      final days = <String, DailyTotal>{
        for (final day in books.dailyTotals(
          ledgerIds: ids,
          currency: currency,
          fromDate: range.fromKey,
          toDate: range.toKey,
        ))
          day.localDate: day,
      };
      final crossesMonth =
          range.start.month !=
          range.end.subtract(const Duration(days: 1)).month;
      trend = <int>[];
      labels = <String>[];
      for (var offset = 0; offset < range.days; offset++) {
        final day = DateTime(
          range.start.year,
          range.start.month,
          range.start.day + offset,
        );
        final total = days[Dates.key(day)];
        trend.add(
          total == null
              ? 0
              : (_kind == EventKind.expense
                    ? total.expenseMinor
                    : total.incomeMinor),
        );
        labels.add(
          _period == _Period.week
              ? DateFormat.E(locale).format(day)
              : (_period == _Period.custom && crossesMonth
                    ? DateFormat.Md(locale).format(day)
                    : '${day.day}'),
        );
      }
    }
    final bucketCount = trend.isEmpty ? 1 : trend.length;
    final average = total ~/ bucketCount;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navStats),
        actions: <Widget>[
          IconButton(
            key: const Key('stats-export'),
            tooltip: l10n.exportThisRange,
            onPressed: () =>
                context.push('/data?from=${range.fromKey}&to=${range.toKey}'),
            icon: const Icon(Icons.ios_share_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<EventKind>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: <ButtonSegment<EventKind>>[
                ButtonSegment(
                  value: EventKind.expense,
                  label: Text(l10n.expense),
                ),
                ButtonSegment(
                  value: EventKind.income,
                  label: Text(l10n.income),
                ),
              ],
              selected: <EventKind>{_kind},
              onSelectionChanged: (value) => setState(() {
                _kind = value.single;
                _selectedCategory = null;
                _selectedBar = null;
              }),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: <Widget>[
          Wrap(
            children: <Widget>[
              for (final period in _Period.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    showCheckmark: false,
                    key: Key('period-${period.name}'),
                    label: Text(switch (period) {
                      _Period.week => l10n.week,
                      _Period.month => l10n.month,
                      _Period.year => l10n.year,
                      _Period.custom => l10n.custom,
                    }),
                    selected: _period == period,
                    onSelected: (_) {
                      if (period == _Period.custom) {
                        _pickCustom();
                        return;
                      }
                      setState(() {
                        _period = period;
                        _selectedCategory = null;
                        _selectedBar = null;
                      });
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Center(
            child: PeriodSwitcher(
              label: _periodLabel(context),
              onTapLabel: _period == _Period.custom ? _pickCustom : null,
              onPrevious: () => _shift(-1),
              onNext: () => _shift(1),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: <Widget>[
                  if (gross == 0)
                    EmptyState(
                      title: l10n.noData,
                      icon: Icons.donut_large_rounded,
                    )
                  else ...<Widget>[
                    DonutChart(
                      segments: <DonutSegment>[
                        for (var index = 0; index < categories.length; index++)
                          DonutSegment(
                            value: categories[index].totalMinor,
                            color: _colorOf(categories[index], index, palette),
                          ),
                      ],
                      selectedIndex: _selectedCategory,
                      onSelect: (index) =>
                          setState(() => _selectedCategory = index),
                      center: _DonutCenter(
                        label: _selectedCategory == null
                            ? l10n.total
                            : categories[_selectedCategory!].name,
                        minor: _selectedCategory == null
                            ? gross
                            : categories[_selectedCategory!].totalMinor,
                        currency: currency,
                        caption: _selectedCategory == null
                            ? l10n.entriesCount(totals.count)
                            : _percent(
                                categories[_selectedCategory!].totalMinor,
                                gross,
                              ),
                      ),
                    ),
                    if (refunds > 0) ...<Widget>[
                      const SizedBox(height: 12),
                      DefaultTextStyle.merge(
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.muted,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text('${l10n.refund} '),
                            Amount(-refunds, currency),
                            Text('  ·  ${l10n.net} '),
                            Amount(total, currency),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          if (categories.isNotEmpty) ...<Widget>[
            _SectionTitle(l10n.topCategories),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: <Widget>[
                  for (var index = 0; index < categories.length; index++)
                    _CategoryRow(
                      total: categories[index],
                      color: _colorOf(categories[index], index, palette),
                      share: gross == 0
                          ? 0
                          : categories[index].totalMinor / gross,
                      percent: _percent(categories[index].totalMinor, gross),
                      currency: currency,
                      highlighted: _selectedCategory == index,
                      onTap:
                          categories[index].categoryId ==
                              CategoryTotal.transferFeesId
                          ? null
                          : () => context.push(
                              '/transactions?category=${categories[index].categoryId}'
                              '&from=${range.fromKey}&to=${range.toKey}'
                              '&title=${Uri.encodeComponent(categories[index].name)}',
                            ),
                    ),
                ],
              ),
            ),
          ],
          _SectionTitle(l10n.trend),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        _selectedBar == null
                            ? l10n.average
                            : labels[_selectedBar!],
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Amount(
                        _selectedBar == null ? average : trend[_selectedBar!],
                        currency,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TrendBars(
                    values: trend,
                    labels: labels,
                    color: accent,
                    selectedIndex: _selectedBar,
                    labelEvery: switch (_period) {
                      _Period.month => 5,
                      _Period.custom => (trend.length / 6).ceil().clamp(
                        1,
                        1000,
                      ),
                      _ => 1,
                    },
                    onSelect: (index) => setState(() => _selectedBar = index),
                  ),
                ],
              ),
            ),
          ),
          if (totals.otherCurrencyCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                l10n.otherCurrencyNote(totals.otherCurrencyCount),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  int _pick(PeriodTotals? totals) => totals == null
      ? 0
      : (_kind == EventKind.expense ? totals.expenseMinor : totals.incomeMinor);

  static Color _colorOf(CategoryTotal total, int index, Palette palette) =>
      total.categoryId == CategoryTotal.transferFeesId
      ? palette.muted
      : CategoryPalette.of(total.color, fallbackIndex: index);

  static String _percent(int part, int whole) {
    if (whole == 0) return '—';
    // Integer basis points, rounded half-up, shown with one decimal.
    final tenths = (part * 1000 * 2 + whole) ~/ (whole * 2);
    return '${tenths ~/ 10}.${tenths % 10}%';
  }
}

class _DonutCenter extends StatelessWidget {
  const _DonutCenter({
    required this.label,
    required this.minor,
    required this.currency,
    required this.caption,
  });

  final String label;
  final int minor;
  final String currency;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = Palette.of(context).muted;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium?.copyWith(color: muted),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Amount(
            minor,
            currency,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          caption,
          style: theme.textTheme.labelSmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.total,
    required this.color,
    required this.share,
    required this.percent,
    required this.currency,
    required this.highlighted,
    required this.onTap,
  });

  final CategoryTotal total;
  final Color color;
  final double share;
  final String percent;
  final String currency;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        color: highlighted ? palette.goldSoft : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: <Widget>[
            CategoryAvatar(icon: CategoryIcons.of(total.icon), color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          total.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                      Text(
                        percent,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Amount(
                        total.totalMinor,
                        currency,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: share,
                      minHeight: 5,
                      color: color,
                      backgroundColor: palette.hairline,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
