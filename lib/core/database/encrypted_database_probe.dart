import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

class EncryptedDatabaseProbeResult {
  const EncryptedDatabaseProbeResult({
    required this.cipherVersion,
    required this.sentinelHidden,
    required this.wrongKeyRejected,
  });

  final String cipherVersion;
  final bool sentinelHidden;
  final bool wrongKeyRejected;
}

class EncryptedDatabaseProbe {
  static const _sentinel = 'phase00-encrypted-sentinel';

  EncryptedDatabaseProbeResult run({
    required String path,
    required Uint8List key,
  }) {
    if (key.length != 32) {
      throw ArgumentError.value(key.length, 'key.length', 'must be 32 bytes');
    }
    final file = File(path);
    file.parent.createSync(recursive: true);
    if (file.existsSync()) file.deleteSync();

    final db = sqlite3.open(path);
    late final String cipherVersion;
    try {
      db.execute("PRAGMA key = \"x'${_hex(key)}'\"");
      cipherVersion =
          db.select('PRAGMA cipher_version').single.values.first! as String;
      db.execute('CREATE TABLE probe(value TEXT NOT NULL)');
      db.execute('INSERT INTO probe(value) VALUES (?)', <Object?>[_sentinel]);
    } finally {
      db.close();
    }

    final sentinelHidden = !_contains(
      file.readAsBytesSync(),
      _sentinel.codeUnits,
    );
    var wrongKeyRejected = false;
    final wrongDb = sqlite3.open(path);
    try {
      wrongDb.execute("PRAGMA key = \"x'${'00' * 32}'\"");
      wrongDb.select('SELECT value FROM probe');
    } on SqliteException {
      wrongKeyRejected = true;
    } finally {
      wrongDb.close();
    }

    return EncryptedDatabaseProbeResult(
      cipherVersion: cipherVersion,
      sentinelHidden: sentinelHidden,
      wrongKeyRejected: wrongKeyRejected,
    );
  }

  static String _hex(List<int> bytes) =>
      bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();

  static bool _contains(List<int> haystack, List<int> needle) {
    for (var start = 0; start <= haystack.length - needle.length; start++) {
      var matches = true;
      for (var offset = 0; offset < needle.length; offset++) {
        if (haystack[start + offset] != needle[offset]) {
          matches = false;
          break;
        }
      }
      if (matches) return true;
    }
    return false;
  }
}
