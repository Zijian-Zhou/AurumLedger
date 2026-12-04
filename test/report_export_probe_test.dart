import 'package:accounting_app/core/reports/report_export_probe.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'PDF and XLSX exporters create their native container signatures',
    () async {
      final probe = ReportExportProbe();
      final pdf = await probe.buildPdf();
      final xlsx = probe.buildXlsx();
      debugPrint('PDF bytes: ${pdf.length}; XLSX bytes: ${xlsx.length}');

      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      expect(xlsx.take(2), <int>[0x50, 0x4B]);
      expect(pdf.length, greaterThan(500));
      expect(xlsx.length, greaterThan(500));
    },
  );
}
