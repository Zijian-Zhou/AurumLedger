import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/data/exchange/entry_import.dart';
import 'package:accounting_app/l10n/app_localizations.dart';
import 'package:accounting_app/shared/money_format.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:accounting_app/shared/select_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Column mapping, validation preview and atomic commit for a table import.
class ImportPage extends ConsumerStatefulWidget {
  const ImportPage({required this.source, super.key});

  final ImportSource source;

  @override
  ConsumerState<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends ConsumerState<ImportPage> {
  late ImportMapping _mapping = ImportMapping.detect(widget.source);
  bool _committing = false;

  static const _primary = <ImportField>[
    ImportField.date,
    ImportField.amount,
    ImportField.type,
    ImportField.account,
    ImportField.category,
    ImportField.note,
  ];

  void _commit(ImportPlan plan) {
    if (_committing) return;
    final l10n = context.l10n;
    setState(() => _committing = true);
    try {
      ref
          .read(storeProvider)
          .commitImport(
            plan,
            fallbackCategoryName: context.isChinese ? '其他' : 'Other',
          );
      showToast(context, l10n.importDone(plan.readyCount));
      context.pop();
    } catch (error) {
      showError(context, error);
      setState(() => _committing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final ledger = ref.watch(currentLedgerProvider);
    final books = ref.watch(booksProvider);
    if (ledger == null) return const Scaffold();
    final plan = _mapping.isUsable
        ? ImportPlanner(books).plan(widget.source, _mapping, ledger)
        : null;
    final muted = theme.textTheme.bodySmall?.copyWith(color: palette.muted);

    // Problem rows first so they are seen; then a sample of ready rows.
    final preview = plan == null
        ? const <ImportRowResult>[]
        : <ImportRowResult>[
            ...plan.rows.where((row) => row.status != RowStatus.ready),
            ...plan.rows.where((row) => row.status == RowStatus.ready),
          ];
    const previewLimit = 100;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.importTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(Icons.table_chart_outlined, color: palette.gold),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.source.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        l10n.rowsInFile(widget.source.rows.length),
                        style: muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '→ ${ledger.name} · ${ledger.baseCurrency}',
                    style: muted,
                  ),
                  if (plan != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final status in RowStatus.values)
                          if (plan.count(status) > 0)
                            _StatusChip(
                              status: status,
                              count: plan.count(status),
                            ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          _Title(l10n.columns),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (final field in _primary) _fieldRow(field),
                Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    title: Text(
                      l10n.moreColumns,
                      style: theme.textTheme.bodyMedium,
                    ),
                    children: <Widget>[
                      for (final field in ImportField.values)
                        if (!_primary.contains(field)) _fieldRow(field),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_mapping.dateOrder != DateOrder.ymd) ...<Widget>[
            _Title(l10n.dateOrder),
            SegmentedButton<DateOrder>(
              showSelectedIcon: false,
              segments: <ButtonSegment<DateOrder>>[
                ButtonSegment(
                  value: DateOrder.dmy,
                  label: Text(l10n.dateOrderDmy),
                ),
                ButtonSegment(
                  value: DateOrder.mdy,
                  label: Text(l10n.dateOrderMdy),
                ),
              ],
              selected: <DateOrder>{_mapping.dateOrder},
              onSelectionChanged: (value) => setState(
                () => _mapping = _mapping.withDateOrder(value.single),
              ),
            ),
            if (_mapping.dateOrderAmbiguous)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(l10n.dateOrderHint, style: muted),
              ),
          ],
          if (plan != null &&
              (plan.newAccounts.isNotEmpty ||
                  plan.newCategories.isNotEmpty ||
                  plan.addedCurrencies.isNotEmpty)) ...<Widget>[
            _Title(l10n.willCreate),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final account in plan.newAccounts)
                  Chip(
                    avatar: Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 18,
                      color: palette.gold,
                    ),
                    label: Text(
                      '${account.name} · ${accountTypeLabel(l10n, account.type)} · ${account.currencies.join(' · ')}',
                    ),
                  ),
                for (final addition in plan.addedCurrencies)
                  Chip(
                    avatar: Icon(
                      Icons.currency_exchange_rounded,
                      size: 18,
                      color: palette.gold,
                    ),
                    label: Text(
                      l10n.importAddsCurrencies(
                        addition.account.name,
                        addition.currencies.join(' · '),
                      ),
                    ),
                  ),
                for (final category in plan.newCategories)
                  Chip(
                    avatar: Icon(
                      Icons.label_outline_rounded,
                      size: 18,
                      color: palette.gold,
                    ),
                    label: Text(
                      category.parentName == null
                          ? category.name
                          : '${category.parentName} › ${category.name}',
                    ),
                  ),
              ],
            ),
          ],
          if (plan != null) ...<Widget>[
            _Title(l10n.transactions),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: <Widget>[
                  for (final row in preview.take(previewLimit))
                    _RowTile(row: row, mapping: _mapping),
                  if (preview.length > previewLimit)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        l10n.moreRows(preview.length - previewLimit),
                        style: muted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (plan == null || plan.readyCount == 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  plan == null ? l10n.importMappingMissing : l10n.importNothing,
                  style: muted,
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('import-commit'),
                onPressed: plan == null || plan.readyCount == 0 || _committing
                    ? null
                    : () => _commit(plan),
                child: Text(l10n.importCommit(plan?.readyCount ?? 0)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldRow(ImportField field) {
    final l10n = context.l10n;
    final header = widget.source.header;
    final sample = widget.source.rows.first;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Row(
        children: <Widget>[
          Expanded(flex: 2, child: Text(fieldLabel(l10n, field))),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: SelectField<int?>(
                key: Key('map-${field.name}'),
                dense: true,
                sheetTitle: fieldLabel(l10n, field),
                value: _mapping.columns[field],
                options: <SelectOption<int?>>[
                  SelectOption<int?>(null, l10n.notUsed, muted: true),
                  for (var index = 0; index < header.length; index++)
                    SelectOption<int?>(
                      index,
                      index < sample.length && sample[index].isNotEmpty
                          ? '${header[index]}  ·  ${sample[index]}'
                          : header[index],
                    ),
                ],
                onChanged: (value) => setState(
                  () => _mapping = _mapping.withColumn(field, value),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String fieldLabel(AppLocalizations l10n, ImportField field) => switch (field) {
  ImportField.id => l10n.fieldId,
  ImportField.date => l10n.date,
  ImportField.time => l10n.fieldTime,
  ImportField.type => l10n.fieldType,
  ImportField.amount => l10n.fieldAmount,
  ImportField.currency => l10n.currency,
  ImportField.account => l10n.account,
  ImportField.accountType => l10n.accountType,
  ImportField.toAccount => l10n.fieldToAccount,
  ImportField.toAccountType => l10n.fieldToAccountType,
  ImportField.toAmount => l10n.fieldToAmount,
  ImportField.fee => l10n.fee,
  ImportField.category => l10n.category,
  ImportField.parentCategory => l10n.fieldParentCategory,
  ImportField.note => l10n.note,
};

String issueLabel(AppLocalizations l10n, ImportIssue issue) => switch (issue) {
  ImportIssue.missingDate => l10n.issueMissingDate,
  ImportIssue.badDate => l10n.issueBadDate,
  ImportIssue.missingAmount => l10n.issueMissingAmount,
  ImportIssue.badAmount => l10n.issueBadAmount,
  ImportIssue.zeroAmount => l10n.issueZeroAmount,
  ImportIssue.unknownType => l10n.issueUnknownType,
  ImportIssue.unsupportedType => l10n.issueUnsupportedType,
  ImportIssue.missingAccount => l10n.issueMissingAccount,
  ImportIssue.missingToAccount => l10n.issueMissingToAccount,
  ImportIssue.sameAccount => l10n.issueSameAccount,
  ImportIssue.currencyMismatch => l10n.issueCurrencyMismatch,
  ImportIssue.missingToAmount => l10n.issueMissingToAmount,
  ImportIssue.badFee => l10n.issueBadFee,
  ImportIssue.unsupportedMovement => l10n.issueUnsupportedMovement,
};

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, required this.count});

  final RowStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final (color, label) = _style(context, status);
    return Container(
      key: Key('status-${status.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$label $count',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color),
      ),
    );
  }
}

(Color, String) _style(BuildContext context, RowStatus status) {
  final palette = Palette.of(context);
  final l10n = context.l10n;
  return switch (status) {
    RowStatus.ready => (palette.income, l10n.statusReady),
    RowStatus.duplicate => (palette.muted, l10n.statusDuplicate),
    RowStatus.unsupported => (palette.gold, l10n.statusUnsupported),
    RowStatus.error => (palette.expense, l10n.statusError),
  };
}

class _RowTile extends StatelessWidget {
  const _RowTile({required this.row, required this.mapping});

  final ImportRowResult row;
  final ImportMapping mapping;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final (color, label) = _style(context, row.status);
    final entry = row.entry;
    final String title;
    final String subtitle;
    if (entry != null) {
      final sign = switch (entry.kind) {
        EventKind.expense => -1,
        EventKind.income => 1,
        _ => 0,
      };
      final amount = MoneyFormat.format(
        sign == 0 ? entry.amountMinor : sign * entry.amountMinor,
        entry.currency,
        signed: sign > 0,
      );
      final date =
          '${entry.date.year}-${entry.date.month.toString().padLeft(2, '0')}-${entry.date.day.toString().padLeft(2, '0')}';
      title = '$date  $amount';
      final parts = <String>[
        _cell(ImportField.account) ?? '',
        if (entry.kind == EventKind.transferOut)
          '→ ${_cell(ImportField.toAccount) ?? ''}',
        entry.categoryName ?? '',
        entry.note ?? '',
      ].where((part) => part.isNotEmpty);
      subtitle = row.status == RowStatus.ready ? parts.join(' · ') : label;
    } else {
      title = row.cells.where((cell) => cell.isNotEmpty).join(' · ');
      subtitle = row.issue == null ? label : issueLabel(l10n, row.issue!);
    }
    return ListTile(
      dense: true,
      leading: Icon(switch (row.status) {
        RowStatus.ready => Icons.check_circle_outline_rounded,
        RowStatus.duplicate => Icons.copy_all_rounded,
        RowStatus.unsupported => Icons.block_rounded,
        RowStatus.error => Icons.error_outline_rounded,
      }, color: color),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontFeatures: tabularFigures,
        ),
      ),
      subtitle: Text(
        '#${row.line}  $subtitle',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: row.status == RowStatus.ready ? null : TextStyle(color: color),
      ),
    );
  }

  String? _cell(ImportField field) {
    final index = mapping.columns[field];
    if (index == null || index >= row.cells.length) return null;
    return row.cells[index].trim();
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Palette.of(context).muted),
      ),
    );
  }
}
