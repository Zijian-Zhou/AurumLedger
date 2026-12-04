import 'dart:convert';
import 'dart:typed_data';

import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/core/money/amount_text.dart';
import 'package:accounting_app/data/book_store.dart';
import 'package:accounting_app/data/exchange/entry_export.dart';
import 'package:accounting_app/data/exchange/entry_import.dart';
import 'package:accounting_app/data/exchange/table_codec.dart';
import 'package:accounting_app/data/sample_data.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final now = DateTime(2026, 3, 15, 9, 30);

  (FinancialDatabase, BookStore) open() {
    final db = FinancialDatabase.fromConnection(sqlite3.openInMemory());
    return (db, BookStore(db, onChanged: () {}, clock: () => now));
  }

  Uint8List csv(String text) => Uint8List.fromList(utf8.encode(text));

  ImportPlan plan(
    FinancialDatabase db,
    LedgerView ledger,
    ImportSource source,
  ) {
    return ImportPlanner(db).plan(source, ImportMapping.detect(source), ledger);
  }

  group('AmountText', () {
    test('parses exact minor units from many notations', () {
      expect(AmountText.parseMinor('1,234.50', 'GBP'), 123450);
      expect(AmountText.parseMinor('1.234,50', 'EUR'), 123450);
      expect(AmountText.parseMinor('12,5', 'EUR'), 1250);
      expect(AmountText.parseMinor('£-3.20', 'GBP'), -320);
      expect(AmountText.parseMinor('(3.20)', 'GBP'), -320);
      expect(AmountText.parseMinor('−7', 'GBP'), -700);
      expect(AmountText.parseMinor('¥1,000', 'JPY'), 1000);
      expect(AmountText.parseMinor('CNY 88.80', 'CNY'), 8880);
      expect(AmountText.parseMinor("1'000.10", 'CHF'), 100010);
      expect(AmountText.parseMinor('0.10000', 'GBP'), 10);
      // Never rounds silently.
      expect(AmountText.parseMinor('0.105', 'GBP'), isNull);
      expect(AmountText.parseMinor('abc', 'GBP'), isNull);
      expect(AmountText.parseMinor('1,23,4', 'GBP'), isNull);
    });
  });

  group('TableCodec', () {
    test('CSV round-trips quotes, delimiters and line breaks', () {
      final table = <List<String>>[
        <String>['note', 'amount'],
        <String>['Say "hi", then\nleave', '1.00'],
        <String>['=HYPERLINK("x")', '-2.50'],
      ];
      final bytes = TableCodec.encodeCsv(table, numericColumns: <int>{1});
      expect(bytes.sublist(0, 3), <int>[0xEF, 0xBB, 0xBF]);
      final decoded = TableCodec.decodeCsv(bytes);
      expect(decoded[1], table[1]);
      // Formula-like text is neutralized; numeric columns stay numeric.
      expect(decoded[2], <String>["'=HYPERLINK(\"x\")", '-2.50']);
    });

    test('CSV detects semicolons and rejects unterminated quotes', () {
      expect(
        TableCodec.decodeCsv(csv('a;b\r\n1;"2;3"\r\n\r\n')),
        <List<String>>[
          <String>['a', 'b'],
          <String>['1', '2;3'],
        ],
      );
      expect(
        () => TableCodec.decodeCsv(csv('a,b\n"open,1')),
        throwsFormatException,
      );
    });

    test('XLSX round-trips text and numbers', () {
      final bytes = TableCodec.encodeXlsx(
        <List<String>>[
          <String>['date', 'amount', 'note'],
          <String>['2026-03-01', '12.5', '=1+1'],
        ],
        numericColumns: <int>{1},
      );
      expect(TableCodec.decodeXlsx(bytes), <List<String>>[
        <String>['date', 'amount', 'note'],
        <String>['2026-03-01', '12.5', '=1+1'],
      ]);
    });
  });

  test('export then import into a fresh ledger reproduces every total', () {
    final (source, sourceStore) = open();
    final ledgerId = seedSampleData(sourceStore, chinese: false);
    final ledger = source.listLedgers().single;
    final file = EntryExporter(source)
        .export(ledger: ledger, format: ExportFormat.csv);
    final exportedRows = TableCodec.decodeCsv(file.bytes).length - 1;
    expect(
      exportedRows,
      source.listEntries(ledgerIds: <String>[ledgerId], limit: 2000).length,
    );

    final (target, targetStore) = open();
    final targetLedgerId = targetStore.createLedger(
      name: 'Imported',
      currency: 'GBP',
      chinese: false,
    );
    final targetLedger = target.listLedgers().single;
    final importSource = ImportSource.read(file.name, file.bytes);
    final importPlan = plan(target, targetLedger, importSource);
    expect(importPlan.count(RowStatus.error), 0);
    expect(importPlan.readyCount, exportedRows);
    // Accounts are recreated with their original types.
    expect(
      importPlan.newAccounts.map((a) => '${a.name}:${a.type.value}').toSet(),
      containsAll(<String>['Credit card:credit', 'Cash:cash']),
    );
    targetStore.commitImport(importPlan, fallbackCategoryName: 'Other');

    for (var back = 0; back < 3; back++) {
      final range = DateRange.month(Dates.addMonths(now, -back));
      PeriodTotals totals(FinancialDatabase db, String id) => db.periodTotals(
        ledgerIds: <String>[id],
        currency: 'GBP',
        fromDate: range.fromKey,
        toDate: range.toKey,
      );
      final expected = totals(source, ledgerId);
      final actual = totals(target, targetLedgerId);
      expect(actual.expenseMinor, expected.expenseMinor);
      expect(actual.incomeMinor, expected.incomeMinor);
    }
    // Account movements match (opening balances are not part of entries).
    int movement(FinancialDatabase db, String ledger, String name) {
      final account = db
          .listAccounts(ledger)
          .singleWhere((a) => a.name == name);
      final opening = db
          .listEntries(ledgerIds: <String>[ledger], limit: 1)
          .isEmpty;
      expect(opening, isFalse);
      return account.balanceMinor;
    }

    final cardBefore = movement(source, ledgerId, 'Credit card');
    expect(movement(target, targetLedgerId, 'Credit card'), cardBefore);

    // Importing the same file again finds only duplicates.
    final again = plan(target, targetLedger, importSource);
    expect(again.readyCount, 0);
    expect(again.count(RowStatus.duplicate), exportedRows);
    // So does importing an app export back into its own database.
    expect(plan(source, ledger, importSource).readyCount, 0);
  });

  test('generic Chinese CSV: aliases, signs, same-day twins, undo', () {
    final (db, store) = open();
    store.createLedger(name: '日常', currency: 'CNY', chinese: true);
    final ledger = db.listLedgers().single;
    final file = csv(
      '日期,收支类型,金额,分类,账户,备注\n'
      '2026/3/5,支出,"1,234.50",餐饮,招商银行,聚餐\n'
      '2026/3/5,支出,12.00,咖啡,招商银行,\n'
      '2026/3/5,支出,12.00,咖啡,招商银行,\n'
      '2026年3月6日,收入,8000,工资,招商银行,\n'
      '2026-03-07,,-30,,现金,打车\n'
      '2026-03-08,退款,5,,现金,\n'
      'not a date,支出,1,,现金,\n',
    );
    final source = ImportSource.read('bank.csv', file);
    final mapping = ImportMapping.detect(source);
    expect(mapping.columns[ImportField.type], 1);
    expect(mapping.columns[ImportField.account], 4);
    final result = ImportPlanner(db).plan(source, mapping, ledger);
    expect(result.readyCount, 5);
    expect(result.count(RowStatus.unsupported), 1);
    expect(result.rows.last.issue, ImportIssue.badDate);
    expect(result.newAccounts.map((a) => a.name), <String>['招商银行', '现金']);
    expect(result.newAccounts.last.type, AccountType.cash);
    expect(result.newCategories.single.name, '咖啡');

    final batch = store.commitImport(result, fallbackCategoryName: '其他');
    final entries = db.listEntries(ledgerIds: <String>[ledger.id]);
    expect(entries, hasLength(5));
    final bank = db
        .listAccounts(ledger.id)
        .singleWhere((a) => a.name == '招商银行');
    expect(bank.balanceMinor, 800000 - 123450 - 2400);
    final taxi = entries.singleWhere((e) => e.note == '打车');
    expect(taxi.kind, EventKind.expense);
    expect(taxi.categoryName, '其他');

    // Re-import: both coffee twins are recognised, nothing doubles.
    expect(ImportPlanner(db).plan(source, mapping, ledger).readyCount, 0);

    store.undoImport(batch);
    expect(db.listEntries(ledgerIds: <String>[ledger.id]), isEmpty);
    expect(db.listImportBatches(ledger.id).single.undoneAt, isNotNull);
    // After undo the same file can be imported again.
    expect(ImportPlanner(db).plan(source, mapping, ledger).readyCount, 5);
  });

  test('undo refuses when an imported entry was edited', () {
    final (db, store) = open();
    store.createLedger(name: 'L', currency: 'GBP', chinese: false);
    final ledger = db.listLedgers().single;
    final source = ImportSource.read(
      'a.csv',
      csv('date,amount,account,category\n2026-03-01,-5,Bank,Food\n'),
    );
    final batch = store.commitImport(
      plan(db, ledger, source),
      fallbackCategoryName: 'Other',
    );
    final entry = db.listEntries(ledgerIds: <String>[ledger.id]).single;
    store.updateEntry(
      entry,
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: 600,
        accountId: entry.accountId!,
        date: DateTime(2026, 3, 1),
        categoryId: entry.categoryId,
      ),
    );
    expect(() => store.undoImport(batch), throwsA(isA<ImportUndoConflict>()));
    expect(
      db.listEntries(ledgerIds: <String>[ledger.id]).single.amountMinor,
      600,
    );
  });

  test('day-first dates are detected; transfers need matching accounts', () {
    final (db, store) = open();
    store.createLedger(name: 'L', currency: 'GBP', chinese: false);
    final ledger = db.listLedgers().single;
    final source = ImportSource.read(
      'b.csv',
      csv(
        'date,type,amount,account,to_account,fee\n'
        '25/03/2026,transfer,100,Bank,Cash,1.50\n'
        '05/03/2026,transfer,100,Bank,Bank,\n'
        '05/03/2026,transfer,100,Bank,,\n',
      ),
    );
    final mapping = ImportMapping.detect(source);
    expect(mapping.dateOrder, DateOrder.dmy);
    expect(mapping.dateOrderAmbiguous, isFalse);
    final result = ImportPlanner(db).plan(source, mapping, ledger);
    expect(result.rows.map((r) => r.issue), <ImportIssue?>[
      null,
      ImportIssue.sameAccount,
      ImportIssue.missingToAccount,
    ]);
    store.commitImport(result, fallbackCategoryName: 'Other');
    final transfer = db.listEntries(ledgerIds: <String>[ledger.id]).single;
    expect(transfer.localDate, '2026-03-25');
    expect(transfer.feeMinor, 150);
  });

  test('backup replaces all data atomically and rejects bad files', () {
    final (source, sourceStore) = open();
    seedSampleData(sourceStore, chinese: false);
    final backup = EntryExporter(source).backup(now);
    final json = utf8.decode(backup.bytes);

    final (target, targetStore) = open();
    targetStore.createLedger(name: 'Old', currency: 'CNY', chinese: false);
    expect(
      () => targetStore.restoreBackup('{"format":"other"}'),
      throwsFormatException,
    );
    expect(target.listLedgers().single.name, 'Old');

    targetStore.restoreBackup(json);
    expect(target.listLedgers().single.name, 'Sample ledger');
    expect(target.exportSnapshotJson(), source.exportSnapshotJson());
    expect(FinancialDatabase.inspectSnapshot(json).counts['ledger'], 1);
  });

  test('migration 2 -> 3 adds import batches to an existing database', () {
    final connection = sqlite3.openInMemory()
      ..execute('PRAGMA foreign_keys = ON')
      ..execute(FinancialDatabase.migrationScript(1))
      ..execute(FinancialDatabase.migrationScript(2))
      ..userVersion = 2;
    final db = FinancialDatabase.fromConnection(connection);
    expect(connection.userVersion, FinancialDatabase.schemaVersion);
    expect(db.rowCount('import_batch'), 0);
  });
}
