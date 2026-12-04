import 'dart:io';

import 'package:accounting_app/core/database/encrypted_database_probe.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('SQLCipher encrypts file content and rejects the wrong key', () {
    final directory = Directory('.dart_tool/test-data')
      ..createSync(recursive: true);
    final path = '${directory.path}/phase00-sqlcipher.db';
    final result = EncryptedDatabaseProbe().run(
      path: path,
      key: Uint8List.fromList(List<int>.generate(32, (index) => index + 1)),
    );
    debugPrint('SQLCipher version: ${result.cipherVersion}');

    expect(result.cipherVersion, isNotEmpty);
    expect(result.sentinelHidden, isTrue);
    expect(result.wrongKeyRejected, isTrue);
  });
}
