import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/features/transactions/entry_detail_sheet.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _KindFilter { all, expense, income, transfer }

/// Month-by-month list with search and kind/category/account filters.
class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({
    this.month,
    this.range,
    this.categoryId,
    this.accountId,
    this.title,
    super.key,
  });

  final DateTime? month;

  /// Fixed range (e.g. from statistics); replaces month browsing.
  final DateRange? range;
  final String? categoryId;
  final String? accountId;
  final String? title;

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  late DateTime _month = Dates.monthStart(widget.month ?? DateTime.now());
  final _search = TextEditingController();
  _KindFilter _kind = _KindFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final ledger = ref.watch(currentLedgerProvider);
    final books = ref.watch(booksProvider);
    if (ledger == null) return const Scaffold();
    final searching = _search.text.trim().isNotEmpty;
    final fixed = widget.range;
    final range = fixed ?? DateRange.month(_month);
    final entries = books.listEntries(
      ledgerIds: <String>[ledger.id],
      // Searching spans all time; browsing is month by month.
      fromDate: searching ? null : range.fromKey,
      toDate: searching ? null : range.toKey,
      search: _search.text,
      categoryId: widget.categoryId,
      accountId: widget.accountId,
      kinds: switch (_kind) {
        _KindFilter.all => null,
        _KindFilter.expense => const <EventKind>[EventKind.expense],
        _KindFilter.income => const <EventKind>[EventKind.income],
        _KindFilter.transfer => const <EventKind>[
          EventKind.transferOut,
          EventKind.transferIn,
          EventKind.cardRepayment,
          EventKind.debtBorrowing,
          EventKind.debtRepayment,
        ],
      },
      limit: 2000,
    );
    final totals = books.periodTotals(
      ledgerIds: <String>[ledger.id],
      currency: ledger.baseCurrency,
      fromDate: range.fromKey,
      toDate: range.toKey,
    );
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? l10n.transactions)),
      body: CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                key: const Key('transaction-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.searchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: searching
                      ? IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .deleteButtonTooltip,
                          onPressed: () => setState(_search.clear),
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: <Widget>[
                  for (final filter in _KindFilter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(switch (filter) {
                          _KindFilter.all => l10n.all,
                          _KindFilter.expense => l10n.expense,
                          _KindFilter.income => l10n.income,
                          _KindFilter.transfer => l10n.transfer,
                        }),
                        selected: _kind == filter,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _kind = filter),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!searching)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
                child: Row(
                  children: <Widget>[
                    if (fixed != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: Text(
                          rangeLabel(context, fixed),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      )
                    else
                      PeriodSwitcher(
                        label: monthLabel(context, _month),
                        onPrevious: () => setState(
                          () => _month = Dates.addMonths(_month, -1),
                        ),
                        onNext: () =>
                            setState(() => _month = Dates.addMonths(_month, 1)),
                      ),
                    const Spacer(),
                    if (widget.categoryId == null && widget.accountId == null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Amount(
                            -totals.expenseMinor,
                            ledger.baseCurrency,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          Amount(
                            totals.incomeMinor,
                            ledger.baseCurrency,
                            signed: true,
                            color: palette.income,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          if (entries.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(
                title: searching ? l10n.noResults : l10n.noEntriesTitle,
                icon: searching
                    ? Icons.search_off_rounded
                    : Icons.receipt_long_rounded,
              ),
            )
          else
            EntryGroupsSliver(
              entries: entries,
              currency: ledger.baseCurrency,
              onTap: (entry) => showEntryDetail(context, entry),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }
}
