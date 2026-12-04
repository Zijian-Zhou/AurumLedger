import 'package:accounting_app/core/database/financial_database.dart';
import 'package:sqlite3/wasm.dart';

/// Browser preview: the same FinancialDatabase engine compiled to WebAssembly,
/// persisted in IndexedDB. Not encrypted; for fictional test data only.
Future<FinancialDatabase> openAppDatabase() async {
  final sqlite = await WasmSqlite3.loadFromUrl(
    Uri.base.resolve('sqlite3.wasm'),
  );
  final fileSystem = await IndexedDbFileSystem.open(dbName: 'aurum-ledger');
  sqlite.registerVirtualFileSystem(fileSystem, makeDefault: true);
  return FinancialDatabase.fromConnection(sqlite.open('/aurum-ledger.db'));
}
