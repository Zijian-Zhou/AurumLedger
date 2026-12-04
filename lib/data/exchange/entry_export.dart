import 'dart:convert';
import 'dart:typed_data';

import 'package:accounting_app/core/database/financial_database.dart';
import 'package:accounting_app/data/exchange/table_codec.dart';
import 'package:accounting_app/shared/money_format.dart';

/// Stable, language-independent column names of the entry table format.
/// Import accepts these plus common English/Chinese aliases.
abstract final class EntryColumns {
  static const id = 'id';
  static const date = 'date';
  static const time = 'time';
  static const type = 'type';
  static const amount = 'amount';
  static const currency = 'currency';
  static const account = 'account';
  static const accountType = 'account_type';
  static const toAccount = 'to_account';
  static const toAccountType = 'to_account_type';
  static const toAmount = 'to_amount';
  static const toCurrency = 'to_currency';
  static const fee = 'fee';
  static const category = 'category';
  static const parentCategory = 'parent_category';
  static const note = 'note';
  static const ledger = 'ledger';

  static const all = <String>[
    id,
    date,
    time,
    type,
    amount,
    currency,
    account,
    accountType,
    toAccount,
    toAccountType,
    toAmount,
    toCurrency,
    fee,
    category,
    parentCategory,
    note,
    ledger,
  ];

  /// Columns written as numbers in XLSX (and never formula-escaped in CSV).
  static final numeric = <int>{
    all.indexOf(amount),
    all.indexOf(toAmount),
    all.indexOf(fee),
  };
}

/// Type names used in the `type` column.
String entryTypeName(EventKind kind) => switch (kind) {
  EventKind.transferOut || EventKind.transferIn => 'transfer',
  _ => kind.value,
};

enum ExportFormat { csv, xlsx }

class ExportFile {
  const ExportFile(this.name, this.bytes, this.mimeType);

  final String name;
  final Uint8List bytes;
  final String mimeType;
}

/// Builds entry tables from the same query the screens use, so exported
/// amounts equal what the app shows.
class EntryExporter {
  EntryExporter(this.database);

  final FinancialDatabase database;

  TextTable buildTable({
    required LedgerView ledger,
    String? fromDate,
    String? toDate,
  }) {
    final types = database.accountTypes();
    final parents = database.categoryParentNames();
    final rows = <List<String>>[EntryColumns.all];
    const page = 2000;
    for (var offset = 0; ; offset += page) {
      final entries = database.listEntries(
        ledgerIds: <String>[ledger.id],
        fromDate: fromDate,
        toDate: toDate,
        limit: page,
        offset: offset,
      );
      // Oldest first reads naturally in a spreadsheet; pages are reversed
      // after collection below.
      for (final entry in entries) {
        rows.add(_row(entry, ledger, types, parents));
      }
      if (entries.length < page) break;
    }
    final body = rows.sublist(1).reversed.toList();
    return <List<String>>[rows.first, ...body];
  }

  ExportFile export({
    required LedgerView ledger,
    required ExportFormat format,
    String? fromDate,
    String? toDate,
  }) {
    final table = buildTable(
      ledger: ledger,
      fromDate: fromDate,
      toDate: toDate,
    );
    final stem = _fileStem(ledger.name, fromDate, toDate);
    return switch (format) {
      ExportFormat.csv => ExportFile(
        '$stem.csv',
        TableCodec.encodeCsv(table, numericColumns: EntryColumns.numeric),
        'text/csv',
      ),
      ExportFormat.xlsx => ExportFile(
        '$stem.xlsx',
        TableCodec.encodeXlsx(table, numericColumns: EntryColumns.numeric),
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      ),
    };
  }

  /// Full plaintext backup of every ledger (the native snapshot format).
  ExportFile backup(DateTime now) {
    final stamp =
        '${now.year}${_two(now.month)}${_two(now.day)}-${_two(now.hour)}${_two(now.minute)}';
    return ExportFile(
      'aurum-backup-$stamp.json',
      Uint8List.fromList(utf8.encode(database.exportSnapshotJson())),
      'application/json',
    );
  }

  List<String> _row(
    EntryView entry,
    LedgerView ledger,
    Map<String, AccountType> types,
    Map<String, String> parents,
  ) {
    final reversed =
        entry.kind == EventKind.transferIn ||
        entry.kind == EventKind.debtBorrowing;
    final isTransfer = entry.isTransfer;
    final fromId = reversed ? entry.counterAccountId : entry.accountId;
    final fromName = reversed ? entry.counterAccountName : entry.accountName;
    final toId = reversed ? entry.accountId : entry.counterAccountId;
    final toName = reversed ? entry.accountName : entry.counterAccountName;
    // For transfers the source side is authoritative for amount/currency.
    final amount = entry.kind == EventKind.transferIn
        ? entry.counterAmountMinor!
        : entry.amountMinor;
    final currency = entry.kind == EventKind.transferIn
        ? entry.counterCurrency!
        : entry.currency;
    final toAmount = !isTransfer
        ? null
        : (entry.kind == EventKind.transferIn
              ? entry.amountMinor
              : entry.counterAmountMinor);
    final toCurrency = !isTransfer
        ? null
        : (entry.kind == EventKind.transferIn
              ? entry.currency
              : entry.counterCurrency);
    final local = entry.occurredAt.toLocal();
    final hasCounter = entry.isMovement && toName != null;
    return <String>[
      entry.id,
      entry.localDate,
      '${_two(local.hour)}:${_two(local.minute)}:${_two(local.second)}',
      entryTypeName(entry.kind),
      MoneyFormat.plain(amount, currency),
      currency,
      fromName ?? '',
      fromId == null ? '' : (types[fromId]?.value ?? ''),
      hasCounter ? toName : '',
      hasCounter && toId != null ? (types[toId]?.value ?? '') : '',
      toAmount == null ? '' : MoneyFormat.plain(toAmount, toCurrency!),
      toCurrency ?? '',
      (entry.feeMinor ?? 0) > 0
          ? MoneyFormat.plain(entry.feeMinor!, currency)
          : '',
      entry.categoryName ?? '',
      entry.categoryId == null ? '' : (parents[entry.categoryId] ?? ''),
      entry.note ?? '',
      ledger.name,
    ];
  }

  static String _fileStem(String ledger, String? from, String? to) {
    final safe = ledger
        .replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '-')
        .replaceAll(RegExp('-+'), '-');
    final range = from == null ? 'all' : '${from}_${to ?? ''}';
    return 'aurum-$safe-$range';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}
