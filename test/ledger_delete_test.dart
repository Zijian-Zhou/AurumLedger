import 'dart:convert';
import 'dart:typed_data';

import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/data/book_store.dart';
import 'package:accounting_app/data/exchange/entry_import.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final now = DateTime(2026, 12, 4, 9, 30);

  (FinancialDatabase, BookStore) open() {
    final db = FinancialDatabase.fromConnection(sqlite3.openInMemory());
    return (db, BookStore(db, onChanged: () {}, clock: () => now));
  }

  ImportPlan plan(FinancialDatabase db, LedgerView ledger, ImportSource src) =>
      ImportPlanner(db).plan(src, ImportMapping.detect(src), ledger);

  test('deleting a ledger removes its data and frees import identities', () {
    final (db, store) = open();
    store.createLedger(name: 'Keep', currency: 'GBP', chinese: false);
    store.createLedger(name: 'Drop', currency: 'GBP', chinese: false);
    final drop = db.listLedgers().singleWhere((l) => l.name == 'Drop');
    final keep = db.listLedgers().singleWhere((l) => l.name == 'Keep');

    final source = ImportSource.read(
      'bank.csv',
      Uint8List.fromList(
        utf8.encode(
          'date,amount,account,category,note\n'
          '2026-11-01,-3.40,Cash,Coffee,coffee\n'
          '2026-11-02,-12.00,Cash,Groceries,shop\n',
        ),
      ),
    );
    store.commitImport(plan(db, drop, source), fallbackCategoryName: 'Other');
    expect(db.listEntries(ledgerIds: <String>[drop.id]), hasLength(2));
    // Before deletion the rows count as duplicates everywhere.
    expect(plan(db, keep, source).readyCount, 0);

    store.deleteLedger(drop.id);

    expect(db.listLedgers().map((l) => l.name), <String>['Keep']);
    expect(db.listEntries(ledgerIds: <String>[drop.id]), isEmpty);
    expect(db.listAccounts(drop.id), isEmpty);
    // The same file can be imported again into the remaining ledger.
    expect(plan(db, keep, source).readyCount, 2);
    expect(() => store.deleteLedger(drop.id), throwsStateError);
  });

  test('the last ledger can be deleted too', () {
    final (db, store) = open();
    store.createLedger(name: 'Only', currency: 'GBP', chinese: false);
    store.deleteLedger(db.listLedgers().single.id);
    expect(db.listLedgers(), isEmpty);
  });
}
