import 'package:sqlite3/common.dart';

/// Native file databases are unavailable on the web; use
/// `FinancialDatabase.fromConnection` with a WebAssembly connection instead.
CommonDatabase openNativeConnection(String path) =>
    throw UnsupportedError('Native SQLCipher files are not available here');
