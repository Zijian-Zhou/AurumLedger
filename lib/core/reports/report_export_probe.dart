import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:pdf/widgets.dart' as pw;

class ReportExportProbe {
  Future<Uint8List> buildPdf() async {
    final document = pw.Document();
    document.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            pw.Text('Aurum Ledger - Phase 00'),
            pw.Text('Currency: GBP'),
            pw.Text('Net surplus: 30.00'),
          ],
        ),
      ),
    );
    return document.save();
  }

  Uint8List buildXlsx() {
    final workbook = Excel.createExcel();
    final sheet = workbook['Summary'];
    sheet.appendRow(<CellValue>[
      TextCellValue('Metric'),
      TextCellValue('Currency'),
      TextCellValue('Exact minor units'),
    ]);
    sheet.appendRow(<CellValue>[
      TextCellValue('Net surplus'),
      TextCellValue('GBP'),
      IntCellValue(3000),
    ]);
    final bytes = workbook.save();
    if (bytes == null) throw StateError('XLSX encoding failed');
    return Uint8List.fromList(bytes);
  }
}
