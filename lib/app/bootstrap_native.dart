import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:accounting_app/core/database/financial_database.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

/// Opens the SQLCipher database in the private app-support directory. The
/// random 256-bit key lives in Android Keystore-backed secure storage.
Future<FinancialDatabase> openAppDatabase() async {
  const storage = FlutterSecureStorage();
  var encodedKey = await storage.read(key: 'database-key-v1');
  if (encodedKey == null) {
    final random = Random.secure();
    encodedKey = base64UrlEncode(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    await storage.write(key: 'database-key-v1', value: encodedKey);
  }
  final directory = await getApplicationSupportDirectory();
  return FinancialDatabase.open(
    path: '${directory.path}/aurum-ledger.db',
    key: Uint8List.fromList(base64Url.decode(encodedKey)),
  );
}
