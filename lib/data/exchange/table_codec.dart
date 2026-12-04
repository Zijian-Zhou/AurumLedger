import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';

/// A rectangular text table: the first row is the header.
typedef TextTable = List<List<String>>;

/// RFC 4180 CSV and XLSX conversion. Every cell is plain text; nothing read
/// from a file is ever evaluated.
abstract final class TableCodec {
  // --- CSV -------------------------------------------------------------------

  /// UTF-8 CSV with a BOM (so spreadsheet apps detect the encoding), CRLF row
  /// ends and quoting only where needed. Text cells that a spreadsheet would
  /// treat as a formula are prefixed with `'`.
  static Uint8List encodeCsv(
    TextTable rows, {
    Set<int> numericColumns = const <int>{},
  }) {
    final buffer = StringBuffer('﻿');
    for (final row in rows) {
      for (var index = 0; index < row.length; index++) {
        if (index > 0) buffer.write(',');
        var cell = row[index];
        if (!numericColumns.contains(index)) cell = neutralizeFormula(cell);
        buffer.write(_quote(cell));
      }
      buffer.write('\r\n');
    }
    return Uint8List.fromList(utf8.encode(buffer.toString()));
  }

  /// Prefixes cells starting with `= + - @` (or a control character) so
  /// spreadsheet software shows them as text instead of running them.
  static String neutralizeFormula(String cell) {
    if (cell.isEmpty) return cell;
    const risky = <String>{'=', '+', '-', '@', '\t', '\r'};
    return risky.contains(cell[0]) ? "'$cell" : cell;
  }

  static String _quote(String cell) {
    final needsQuotes =
        cell.contains(',') ||
        cell.contains('"') ||
        cell.contains('\n') ||
        cell.contains('\r') ||
        cell.startsWith(' ') ||
        cell.endsWith(' ');
    if (!needsQuotes) return cell;
    return '"${cell.replaceAll('"', '""')}"';
  }

  /// Decodes CSV bytes: UTF-8 (BOM optional; invalid sequences rejected),
  /// delimiter detected among `,` `;` and tab, quoted fields with embedded
  /// delimiters, quotes and line breaks. Blank lines are dropped.
  static TextTable decodeCsv(Uint8List bytes) {
    var text = utf8.decode(bytes);
    if (text.startsWith('﻿')) text = text.substring(1);
    final delimiter = _detectDelimiter(text);
    final rows = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    var inQuotes = false;
    var index = 0;
    void endCell() {
      row.add(cell.toString());
      cell.clear();
    }

    void endRow() {
      endCell();
      if (!(row.length == 1 && row.single.trim().isEmpty)) rows.add(row);
      row = <String>[];
    }

    while (index < text.length) {
      final char = text[index];
      if (inQuotes) {
        if (char == '"') {
          if (index + 1 < text.length && text[index + 1] == '"') {
            cell.write('"');
            index++;
          } else {
            inQuotes = false;
          }
        } else {
          cell.write(char);
        }
      } else if (char == '"' && cell.isEmpty) {
        inQuotes = true;
      } else if (char == delimiter) {
        endCell();
      } else if (char == '\r') {
        if (index + 1 < text.length && text[index + 1] == '\n') index++;
        endRow();
      } else if (char == '\n') {
        endRow();
      } else {
        cell.write(char);
      }
      index++;
    }
    if (inQuotes) {
      throw const FormatException('Unterminated quoted field');
    }
    if (cell.isNotEmpty || row.isNotEmpty) endRow();
    return rows;
  }

  static String _detectDelimiter(String text) {
    final firstLine = text.split(RegExp(r'\r?\n')).first;
    var best = ',';
    var bestCount = 0;
    for (final candidate in const <String>[',', ';', '\t']) {
      // Count outside quotes only.
      var count = 0;
      var quoted = false;
      for (final char in firstLine.split('')) {
        if (char == '"') quoted = !quoted;
        if (!quoted && char == candidate) count++;
      }
      if (count > bestCount) {
        best = candidate;
        bestCount = count;
      }
    }
    return best;
  }

  // --- XLSX ------------------------------------------------------------------

  /// One worksheet; [numericColumns] are written as numbers so the sheet can
  /// sum them, everything else as text (never as formulas).
  static Uint8List encodeXlsx(
    TextTable rows, {
    String sheetName = 'Entries',
    Set<int> numericColumns = const <int>{},
  }) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet()!;
    excel.rename(defaultSheet, sheetName);
    final sheet = excel[sheetName];
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      sheet.appendRow(<CellValue?>[
        for (var c = 0; c < row.length; c++)
          r > 0 && numericColumns.contains(c) && row[c].isNotEmpty
              ? _number(row[c])
              : TextCellValue(row[c]),
      ]);
    }
    final bytes = excel.encode();
    if (bytes == null) throw StateError('Could not build the spreadsheet');
    return Uint8List.fromList(bytes);
  }

  static CellValue _number(String text) {
    final integer = int.tryParse(text);
    if (integer != null) return IntCellValue(integer);
    // Display value only; the CSV/stored minor units stay authoritative.
    return DoubleCellValue(double.parse(text));
  }

  /// Reads the first non-empty worksheet as text. Formula cells contribute
  /// nothing executable: only their cached/display value is read.
  static TextTable decodeXlsx(Uint8List bytes) {
    final excel = Excel.decodeBytes(bytes);
    for (final table in excel.tables.values) {
      final rows = <List<String>>[];
      for (final row in table.rows) {
        final cells = <String>[for (final cell in row) _cellText(cell?.value)];
        while (cells.isNotEmpty && cells.last.isEmpty) {
          cells.removeLast();
        }
        if (cells.isNotEmpty) rows.add(cells);
      }
      if (rows.isNotEmpty) return rows;
    }
    return <List<String>>[];
  }

  static String _cellText(CellValue? value) {
    return switch (value) {
      null => '',
      TextCellValue() => value.value.toString(),
      IntCellValue() => value.value.toString(),
      // Spreadsheet doubles are binary; keep up to 10 places without noise.
      DoubleCellValue() => _plainDouble(value.value),
      DateCellValue() =>
        '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}',
      DateTimeCellValue() =>
        '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}',
      TimeCellValue() =>
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}',
      BoolCellValue() => value.value ? 'TRUE' : 'FALSE',
      FormulaCellValue() => '',
    };
  }

  static String _plainDouble(double value) {
    var text = value.toStringAsFixed(10);
    text = text.replaceFirst(RegExp(r'0+$'), '');
    if (text.endsWith('.')) text = text.substring(0, text.length - 1);
    return text == '-0' ? '0' : text;
  }
}
