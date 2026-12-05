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
    // Duplicates are judged within the target ledger.
    expect(plan(db, drop, source).readyCount, 0);
    expect(plan(db, keep, source).readyCount, 2);

    store.deleteLedger(drop.id);

    expect(db.listLedgers().map((l) => l.name), <String>['Keep']);
    expect(db.listEntries(ledgerIds: <String>[drop.id]), isEmpty);
    expect(db.listAccounts(drop.id), isEmpty);
    // The same file can still be imported into the remaining ledger.
    expect(plan(db, keep, source).readyCount, 2);
    expect(() => store.deleteLedger(drop.id), throwsStateError);
  });

  test('the last ledger can be deleted too', () {
    final (db, store) = open();
    store.createLedger(name: 'Only', currency: 'GBP', chinese: false);
    store.deleteLedger(db.listLedgers().single.id);
    expect(db.listLedgers(), isEmpty);
  });

  test('deleted entries no longer block importing them again', () {
    final (db, store) = open();
    store.createLedger(name: 'L', currency: 'GBP', chinese: false);
    final ledger = db.listLedgers().single;
    final food = db.listCategories(ledger.id, EventKind.expense).first.id;
    final account = store.createAccount(
      ledgerId: ledger.id,
      name: 'Cash',
      type: AccountType.cash,
      currency: 'GBP',
    );
    String add(int minor) => store.addEntry(
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: minor,
        accountId: account,
        date: DateTime(2026, 11, 1),
        categoryId: food,
      ),
    );

    // This app's own export carries event ids.
    final kept = add(100);
    final deleted = add(200);
    final edited = add(300);
    store.deleteEntry(deleted);
    final view = db.findEntry(edited)!;
    store.updateEntry(
      view,
      EntryDraft(
        kind: EventKind.expense,
        amountMinor: 350,
        accountId: account,
        date: DateTime(2026, 11, 1),
        categoryId: food,
      ),
    );
    expect(db.hasImportedSource('aurum', kept), isTrue);
    expect(db.hasImportedSource('aurum', deleted), isFalse);
    // An edited entry is still in the books under its new revision.
    expect(db.hasImportedSource('aurum', edited), isTrue);

    // Rows imported from another tool: delete them all, import again.
    final source = ImportSource.read(
      'bank.csv',
      Uint8List.fromList(
        utf8.encode(
          'date,amount,account,category\n'
          '2026-11-03,-3.40,Cash,Coffee\n'
          '2026-11-04,-12.00,Cash,Groceries\n',
        ),
      ),
    );
    store.commitImport(plan(db, ledger, source), fallbackCategoryName: 'Other');
    expect(plan(db, ledger, source).readyCount, 0);
    for (final entry in db.listEntries(ledgerIds: <String>[ledger.id])) {
      if (entry.note == null && entry.amountMinor.abs() >= 340) {
        store.deleteEntry(entry.id);
      }
    }
    final again = plan(db, ledger, source);
    expect(again.readyCount, 2);
    store.commitImport(again, fallbackCategoryName: 'Other');
    expect(plan(db, ledger, source).readyCount, 0);
  });

  test('duplicates are found by content, not by id', () {
    final (db, store) = open();
    store.createLedger(name: 'L', currency: 'GBP', chinese: false);
    final ledger = db.listLedgers().single;
    ImportSource csv(String body) => ImportSource.read(
      'x.csv',
      Uint8List.fromList(
        utf8.encode('id,date,amount,account,category,note\n$body'),
      ),
    );
    store.commitImport(
      plan(
        db,
        ledger,
        csv(
          '1,2026-11-01,-3.75,Cash,Food,bread\n'
          '2,2026-11-01,-3.75,Cash,Food,bread\n'
          '3,2026-11-02,-9.00,Cash,Food,\n',
        ),
      ),
      fallbackCategoryName: 'Other',
    );
    // Other ids (or this app's own UUIDs), same content: all duplicates.
    final same = plan(
      db,
      ledger,
      csv(
        'a5a8b6f0-0000-4000-8000-000000000001,2026-11-01,-3.75,cash,Groceries,Bread\n'
        'x,2026-11-01,-3.75,Cash,Food,bread\n'
        'y,2026-11-02,-9.00,Cash,Food,\n',
      ),
    );
    expect(same.readyCount, 0);
    // A third identical purchase that day, or a changed amount, is new.
    final changed = plan(
      db,
      ledger,
      csv(
        '1,2026-11-01,-3.75,Cash,Food,bread\n'
        '2,2026-11-01,-3.75,Cash,Food,bread\n'
        '4,2026-11-01,-3.75,Cash,Food,bread\n'
        '3,2026-11-02,-9.50,Cash,Food,\n',
      ),
    );
    expect(changed.readyCount, 2);
    store.commitImport(changed, fallbackCategoryName: 'Other');
    expect(db.listEntries(ledgerIds: <String>[ledger.id]), hasLength(5));
  });
}
