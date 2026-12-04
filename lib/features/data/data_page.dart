import 'dart:convert';

import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/data/exchange/entry_export.dart';
import 'package:accounting_app/data/exchange/entry_import.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:accounting_app/shared/file_io.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

enum _Range { all, month, year, custom }

/// Export (CSV/Excel/backup), import and restore, plus import history.
class DataPage extends ConsumerStatefulWidget {
  const DataPage({this.initialRange, super.key});

  /// Preselected custom range, e.g. "export this range" from statistics.
  final DateRange? initialRange;

  @override
  ConsumerState<DataPage> createState() => _DataPageState();
}

class _DataPageState extends ConsumerState<DataPage> {
  late _Range _range = widget.initialRange == null ? _Range.all : _Range.custom;
  late DateRange? _custom = widget.initialRange;
  bool _busy = false;

  DateRange? get _selected {
    final today = DateTime.now();
    return switch (_range) {
      _Range.all => null,
      _Range.month => DateRange.month(today),
      _Range.year => DateRange.year(today.year),
      _Range.custom => _custom,
    };
  }

  Future<void> _pickCustom() async {
    final current = _custom ?? DateRange.month(DateTime.now());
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
      _range = _Range.custom;
      _custom = DateRange(
        Dates.dateOnly(picked.start),
        DateTime(picked.end.year, picked.end.month, picked.end.day + 1),
      );
    });
  }

  /// Runs file work with a busy indicator and uniform error handling.
  /// Dialogs and navigation happen outside, so the indicator never spins
  /// while waiting for the user.
  Future<T?> _run<T>(Future<T?> Function() action) async {
    if (_busy) return null;
    setState(() => _busy = true);
    try {
      return await action();
    } on FileTooLarge {
      if (mounted) showToast(context, context.l10n.fileTooLarge);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return null;
  }

  Future<void> _save(ExportFile file) async {
    final saved = await ref.read(fileIoProvider).save(file);
    if (saved && mounted) {
      showToast(context, context.l10n.savedFile(file.name));
    }
  }

  void _export(LedgerView ledger, ExportFormat format) => _run(() async {
    final range = _selected;
    final file = EntryExporter(ref.read(booksProvider)).export(
      ledger: ledger,
      format: format,
      fromDate: range?.fromKey,
      toDate: range?.toKey,
    );
    await _save(file);
  });

  void _exportBackup() => _run(() async {
    await _save(EntryExporter(ref.read(booksProvider)).backup(DateTime.now()));
  });

  Future<void> _import() async {
    final l10n = context.l10n;
    final source = await _run<ImportSource>(() async {
      final picked = await ref.read(fileIoProvider).pick(const <String>[
        'csv',
        'xlsx',
        'txt',
        'tsv',
      ]);
      if (picked == null) return null;
      try {
        return ImportSource.read(picked.name, picked.bytes);
      } on FormatException {
        if (mounted) showToast(context, l10n.fileUnreadable);
        return null;
      }
    });
    if (source != null && mounted) await context.push('/import', extra: source);
  }

  Future<void> _restore() async {
    final l10n = context.l10n;
    final backup = await _run<(String, Map<String, int>)>(() async {
      final picked = await ref.read(fileIoProvider).pick(const <String>[
        'json',
      ]);
      if (picked == null) return null;
      try {
        final json = utf8.decode(picked.bytes);
        return (json, FinancialDatabase.inspectSnapshot(json).counts);
      } on FormatException {
        if (mounted) showToast(context, l10n.backupInvalid);
        return null;
      }
    });
    if (backup == null || !mounted) return;
    final (json, counts) = backup;
    final confirmed = await confirmAction(
      context,
      title: l10n.restoreConfirmTitle,
      body: l10n.restoreConfirmBody(
        counts['ledger'] ?? 0,
        counts['financial_event'] ?? 0,
      ),
      confirmLabel: l10n.restore,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final restored = await _run<bool>(() async {
      try {
        ref.read(storeProvider).restoreBackup(json);
        return true;
      } on FormatException {
        if (mounted) showToast(context, l10n.backupInvalid);
        return false;
      }
    });
    if (restored != true || !mounted) return;
    // Preferences (theme, language, ledger) come from the backup too.
    ref.invalidate(settingsProvider);
    showToast(context, l10n.restored);
  }

  Future<void> _undo(ImportBatchView batch) async {
    final l10n = context.l10n;
    final confirmed = await confirmAction(
      context,
      title: l10n.undoImportTitle,
      body: l10n.undoImportBody,
      confirmLabel: l10n.undo,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      ref.read(storeProvider).undoImport(batch.id);
      showToast(context, l10n.undone);
    } on ImportUndoConflict {
      showToast(context, l10n.importUndoConflict);
    } catch (error) {
      showError(context, error);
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
    final batches = books.listImportBatches(ledger.id);
    final range = _selected;
    final muted = theme.textTheme.bodySmall?.copyWith(color: palette.muted);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.dataTitle),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: <Widget>[
          _Section(l10n.exportEntries),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${ledger.name} · ${ledger.baseCurrency}',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final option in _Range.values)
                        ChoiceChip(
                          key: Key('export-range-${option.name}'),
                          showCheckmark: false,
                          label: Text(switch (option) {
                            _Range.all => l10n.allTime,
                            _Range.month => l10n.thisMonth,
                            _Range.year => l10n.thisYear,
                            _Range.custom => l10n.custom,
                          }),
                          selected: _range == option,
                          onSelected: (_) {
                            if (option == _Range.custom) {
                              _pickCustom();
                            } else {
                              setState(() => _range = option);
                            }
                          },
                        ),
                    ],
                  ),
                  if (range != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(rangeLabel(context, range), style: muted),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.tonalIcon(
                          key: const Key('export-csv'),
                          onPressed: _busy
                              ? null
                              : () => _export(ledger, ExportFormat.csv),
                          icon: const Icon(Icons.description_outlined),
                          label: Text(l10n.exportCsv),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          key: const Key('export-xlsx'),
                          onPressed: _busy
                              ? null
                              : () => _export(ledger, ExportFormat.xlsx),
                          icon: const Icon(Icons.grid_on_rounded),
                          label: Text(l10n.exportExcel),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.lock_open_rounded,
                        size: 16,
                        color: palette.muted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(l10n.plaintextWarning, style: muted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          _Section(l10n.importEntries),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              key: const Key('import-entries'),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              leading: const Icon(Icons.upload_file_rounded),
              title: Text(l10n.importEntries),
              subtitle: Text(l10n.importEntriesBody),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _busy ? null : _import,
            ),
          ),
          _Section(l10n.fullBackup),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                ListTile(
                  key: const Key('export-backup'),
                  leading: const Icon(Icons.save_alt_rounded),
                  title: Text(l10n.exportBackup),
                  subtitle: Text(l10n.exportBackupBody),
                  onTap: _busy ? null : _exportBackup,
                ),
                ListTile(
                  key: const Key('restore-backup'),
                  leading: Icon(
                    Icons.settings_backup_restore_rounded,
                    color: palette.expense,
                  ),
                  title: Text(l10n.restoreBackup),
                  subtitle: Text(l10n.restoreBackupBody),
                  onTap: _busy ? null : _restore,
                ),
              ],
            ),
          ),
          if (batches.isNotEmpty) ...<Widget>[
            _Section(l10n.importHistory),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: <Widget>[
                  for (final batch in batches)
                    ListTile(
                      leading: Icon(
                        batch.undoneAt == null
                            ? Icons.inventory_2_outlined
                            : Icons.undo_rounded,
                        color: palette.muted,
                      ),
                      title: Text(
                        batch.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${DateFormat.yMMMd(context.localeName).add_Hm().format(batch.createdAt.toLocal())}\n'
                        '${l10n.importSummary(batch.importedCount, batch.skippedCount)}',
                      ),
                      isThreeLine: true,
                      trailing: batch.undoneAt != null
                          ? Text(l10n.undone, style: muted)
                          : TextButton(
                              key: Key('undo-${batch.id}'),
                              onPressed: () => _undo(batch),
                              child: Text(l10n.undo),
                            ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);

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
