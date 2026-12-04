import 'dart:convert';
import 'dart:typed_data';

import 'package:accounting_app/app/app.dart';
import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/data/exchange/entry_export.dart';
import 'package:accounting_app/data/exchange/table_codec.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:accounting_app/shared/file_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Stands in for the system file dialogs.
class FakeFileIo implements FileIo {
  PickedFile? next;
  final saved = <ExportFile>[];

  @override
  Future<PickedFile?> pick(List<String> extensions) async => next;

  @override
  Future<bool> save(ExportFile file) async {
    saved.add(file);
    return true;
  }
}

void main() {
  late FinancialDatabase db;
  late FakeFileIo files;

  setUp(() {
    db = FinancialDatabase.fromConnection(sqlite3.openInMemory());
    files = FakeFileIo();
  });
  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          fileIoProvider.overrideWithValue(files),
        ],
        child: const AurumApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('welcome-locale-en')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('currency-GBP')));
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();
  }

  /// Scrolls [finder] to the middle of its list so taps never land under
  /// the app bar.
  Future<void> show(WidgetTester tester, Finder finder) async {
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
  }

  Future<void> openData(WidgetTester tester) async {
    await tester.tap(find.text('Me').last);
    await tester.pumpAndSettle();
    await show(tester, find.byKey(const Key('open-data')));
    await tester.tap(find.byKey(const Key('open-data')));
    await tester.pumpAndSettle();
  }

  testWidgets('import preview, commit, export, undo and restore', (
    tester,
  ) async {
    await pumpApp(tester);
    await openData(tester);

    final today = Dates.key(DateTime.now());
    files.next = PickedFile(
      'bank.csv',
      Uint8List.fromList(
        utf8.encode(
          'Date,Description,Amount,Account,Category\n'
          '$today,Coffee,-3.40,Current account,Coffee\n'
          '$today,Refund?,abc,Current account,\n'
          '$today,Salary,2500.00,Current account,Salary\n',
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('import-entries')));
    await tester.pumpAndSettle();

    // Preview: columns detected, one bad row flagged, one new category.
    expect(find.text('Import preview'), findsOneWidget);
    expect(find.text('Ready 2'), findsOneWidget);
    expect(find.text('Error 1'), findsOneWidget);
    expect(find.textContaining('Amount not recognised'), findsOneWidget);
    expect(find.text('Coffee'), findsWidgets);
    // Map the description column to the note field via the dropdown.
    await tester.tap(find.byKey(const Key('map-note')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Description  ·  Coffee').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import-commit')));
    await tester.pumpAndSettle();

    expect(find.text('Imported 2 entries'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('bank.csv'), 200);
    expect(find.text('bank.csv'), findsOneWidget);
    final ledgerId = db.listLedgers().single.id;
    final entries = db.listEntries(ledgerIds: <String>[ledgerId]);
    expect(
      entries.map((e) => e.note),
      containsAll(<String>['Coffee', 'Salary']),
    );

    // Export the month as CSV: the same two entries, stable headers.
    await show(tester, find.byKey(const Key('export-range-month')));
    await tester.tap(find.byKey(const Key('export-range-month')));
    await tester.pumpAndSettle();
    await show(tester, find.byKey(const Key('export-csv')));
    await tester.tap(find.byKey(const Key('export-csv')));
    await tester.pumpAndSettle();
    final table = TableCodec.decodeCsv(files.saved.single.bytes);
    expect(table.first, EntryColumns.all);
    expect(
      table.skip(1).map((row) => row[4]),
      unorderedEquals(<String>['3.40', '2500.00']),
    );

    // Backup now, then undo the import.
    await show(tester, find.byKey(const Key('export-backup')));
    await tester.tap(find.byKey(const Key('export-backup')));
    await tester.pumpAndSettle();
    final backup = files.saved.last;
    expect(backup.name, endsWith('.json'));

    final undo = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('undo-'),
    );
    await tester.scrollUntilVisible(undo, 200);
    await tester.tap(undo);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-action')));
    await tester.pumpAndSettle();
    expect(db.listEntries(ledgerIds: <String>[ledgerId]), isEmpty);
    expect(find.text('Undone'), findsWidgets);

    // Restoring the backup brings the entries back.
    files.next = PickedFile('backup.json', backup.bytes);
    await show(tester, find.byKey(const Key('restore-backup')));
    await tester.tap(find.byKey(const Key('restore-backup')));
    await tester.pumpAndSettle();
    expect(find.text('Replace all data?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-action')));
    await tester.pumpAndSettle();
    expect(find.text('Backup restored'), findsOneWidget);
    expect(db.listEntries(ledgerIds: <String>[ledgerId]), hasLength(2));

    // A file that is not a backup is refused without touching data.
    files.next = PickedFile('x.json', Uint8List.fromList(utf8.encode('{}')));
    await show(tester, find.byKey(const Key('restore-backup')));
    await tester.tap(find.byKey(const Key('restore-backup')));
    await tester.pumpAndSettle();
    expect(
      find.text('This is not a valid Aurum Ledger backup.'),
      findsOneWidget,
    );
    expect(db.listEntries(ledgerIds: <String>[ledgerId]), hasLength(2));
  });

  testWidgets('statistics custom range', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Stats').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('period-custom')));
    await tester.pumpAndSettle();
    // The range picker opens on the current month; accept it.
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final month = DateRange.month(DateTime.now());
    final chip = tester.widget<ChoiceChip>(
      find.byKey(const Key('period-custom')),
    );
    expect(chip.selected, isTrue);
    expect(find.textContaining('–'), findsOneWidget);
    expect(month.days, greaterThan(27));
    // "Export this range" opens the data page with the range preselected.
    await tester.tap(find.byKey(const Key('stats-export')));
    await tester.pumpAndSettle();
    final custom = tester.widget<ChoiceChip>(
      find.byKey(const Key('export-range-custom')),
    );
    expect(custom.selected, isTrue);
  });
}
