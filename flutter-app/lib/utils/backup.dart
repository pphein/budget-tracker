import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;

import 'pin.dart' show pbkdf2;

const String kBackupApp = 'budget-tracker-flutter-backup';
const int kBackupVersion = 1;
const int kBackupIterations = 250000;

class BackupEnvelope {
  final String app;
  final int version;
  final String createdAt;
  final int iterations;
  final String salt; // base64
  final String iv; // base64
  final String ciphertext; // base64 (includes GCM auth tag)

  const BackupEnvelope({
    required this.app,
    required this.version,
    required this.createdAt,
    required this.iterations,
    required this.salt,
    required this.iv,
    required this.ciphertext,
  });

  Map<String, Object?> toMap() => {
        'app': app,
        'version': version,
        'createdAt': createdAt,
        'iterations': iterations,
        'salt': salt,
        'iv': iv,
        'ciphertext': ciphertext,
      };

  factory BackupEnvelope.fromMap(Map<String, Object?> map) => BackupEnvelope(
        app: map['app'] as String,
        version: map['version'] as int,
        createdAt: map['createdAt'] as String,
        iterations: map['iterations'] as int,
        salt: map['salt'] as String,
        iv: map['iv'] as String,
        ciphertext: map['ciphertext'] as String,
      );
}

/// Encrypts [payload] (the full exportable app-data JSON object) with a key
/// derived from [password] via PBKDF2-SHA256, AES-GCM. Excludes device-local
/// / disposable data by convention — callers should omit pinHash/salt,
/// biometric credential, storage-engine choice, and price-history caches
/// from [payload] before calling this.
String buildBackupEnvelope(String password, Map<String, Object?> payload) {
  final rand = Random.secure();
  final salt = Uint8List.fromList(List.generate(16, (_) => rand.nextInt(256)));
  final ivBytes = Uint8List.fromList(List.generate(12, (_) => rand.nextInt(256)));

  final keyBytes = pbkdf2(password, salt, kBackupIterations, 32);
  final key = enc.Key(keyBytes);
  final iv = enc.IV(ivBytes);
  final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.gcm));

  final plainBytes = utf8.encode(jsonEncode(payload));
  final encrypted = encrypter.encryptBytes(plainBytes, iv: iv);

  final envelope = BackupEnvelope(
    app: kBackupApp,
    version: kBackupVersion,
    createdAt: DateTime.now().toIso8601String(),
    iterations: kBackupIterations,
    salt: base64Encode(salt),
    iv: base64Encode(ivBytes),
    ciphertext: encrypted.base64,
  );
  return jsonEncode(envelope.toMap());
}

/// Throws [FormatException] for a malformed envelope, or
/// [BackupDecryptException] for a wrong password / corrupted ciphertext —
/// both before anything about the app's existing data has been touched, so
/// restore stays atomic from the caller's point of view.
Map<String, Object?> restoreBackupEnvelope(String password, String envelopeJson) {
  final map = jsonDecode(envelopeJson) as Map<String, Object?>;
  if (map['app'] != kBackupApp) {
    throw const FormatException('Not a recognized backup file');
  }
  final envelope = BackupEnvelope.fromMap(map);

  final salt = base64Decode(envelope.salt);
  final ivBytes = base64Decode(envelope.iv);
  final keyBytes = pbkdf2(password, salt, envelope.iterations, 32);
  final key = enc.Key(keyBytes);
  final iv = enc.IV(ivBytes);
  final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.gcm));

  try {
    final decrypted = encrypter.decryptBytes(
      enc.Encrypted.fromBase64(envelope.ciphertext),
      iv: iv,
    );
    final jsonStr = utf8.decode(decrypted);
    return jsonDecode(jsonStr) as Map<String, Object?>;
  } catch (_) {
    throw BackupDecryptException();
  }
}

class BackupDecryptException implements Exception {
  @override
  String toString() => 'Incorrect password or corrupted backup file';
}
