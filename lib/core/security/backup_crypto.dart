import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class BackupEnvelope {
  const BackupEnvelope({
    required this.salt,
    required this.nonce,
    required this.cipherText,
    required this.mac,
  });

  final List<int> salt;
  final List<int> nonce;
  final List<int> cipherText;
  final List<int> mac;

  Map<String, Object> toJson() => <String, Object>{
    'version': 1,
    'kdf': 'argon2id',
    'cipher': 'aes-256-gcm',
    'salt': base64Encode(salt),
    'nonce': base64Encode(nonce),
    'ciphertext': base64Encode(cipherText),
    'mac': base64Encode(mac),
  };

  factory BackupEnvelope.fromJson(Map<String, Object?> json) {
    if (json['version'] != 1 ||
        json['kdf'] != 'argon2id' ||
        json['cipher'] != 'aes-256-gcm') {
      throw const FormatException('Unsupported backup envelope');
    }
    return BackupEnvelope(
      salt: base64Decode(json['salt']! as String),
      nonce: base64Decode(json['nonce']! as String),
      cipherText: base64Decode(json['ciphertext']! as String),
      mac: base64Decode(json['mac']! as String),
    );
  }
}

class BackupCrypto {
  BackupCrypto({Random? random}) : _random = random ?? Random.secure();

  final Random _random;
  final Cipher _cipher = AesGcm.with256bits();
  final Argon2id _kdf = Argon2id(
    memory: 19 * 1024,
    iterations: 2,
    parallelism: 1,
    hashLength: 32,
  );

  Future<BackupEnvelope> encrypt({
    required List<int> clearText,
    required String password,
    List<int>? salt,
    List<int>? nonce,
  }) async {
    final actualSalt = salt ?? _randomBytes(16);
    final actualNonce = nonce ?? _randomBytes(12);
    final key = await _deriveKey(password, actualSalt);
    final box = await _cipher.encrypt(
      clearText,
      secretKey: key,
      nonce: actualNonce,
    );
    return BackupEnvelope(
      salt: actualSalt,
      nonce: box.nonce,
      cipherText: box.cipherText,
      mac: box.mac.bytes,
    );
  }

  Future<Uint8List> decrypt({
    required BackupEnvelope envelope,
    required String password,
  }) async {
    final key = await _deriveKey(password, envelope.salt);
    final bytes = await _cipher.decrypt(
      SecretBox(
        envelope.cipherText,
        nonce: envelope.nonce,
        mac: Mac(envelope.mac),
      ),
      secretKey: key,
    );
    return Uint8List.fromList(bytes);
  }

  Future<SecretKey> _deriveKey(String password, List<int> salt) {
    return _kdf.deriveKeyFromPassword(password: password, nonce: salt);
  }

  List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => _random.nextInt(256), growable: false);
}
