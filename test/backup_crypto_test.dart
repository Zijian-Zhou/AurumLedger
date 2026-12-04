import 'dart:convert';

import 'package:accounting_app/core/security/backup_crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Argon2id and AES-GCM round-trip and reject tampering', () async {
    final crypto = BackupCrypto();
    final clearText = utf8.encode('{"amount_minor":10001,"currency":"GBP"}');
    final envelope = await crypto.encrypt(
      clearText: clearText,
      password: 'phase-zero-test-password',
      salt: List<int>.generate(16, (index) => index),
      nonce: List<int>.generate(12, (index) => index + 16),
    );

    final decoded = BackupEnvelope.fromJson(envelope.toJson());
    expect(
      await crypto.decrypt(
        envelope: decoded,
        password: 'phase-zero-test-password',
      ),
      clearText,
    );

    final tampered = BackupEnvelope(
      salt: decoded.salt,
      nonce: decoded.nonce,
      cipherText: <int>[
        decoded.cipherText.first ^ 1,
        ...decoded.cipherText.skip(1),
      ],
      mac: decoded.mac,
    );
    expect(
      () => crypto.decrypt(
        envelope: tampered,
        password: 'phase-zero-test-password',
      ),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });
}
