import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:shared_preferences/shared_preferences.dart';

import 'pin.dart' show pbkdf2;

/// Data-encryption-key (DEK) lifecycle for envelope encryption of live
/// transaction data — a straight 1:1 port of web's `src/utils/dataKey.js`.
/// A random DEK encrypts transaction fields; the DEK itself is wrapped
/// (AES-GCM) under a key derived from the user's PIN via PBKDF2. Only the
/// wrapped DEK is ever persisted — the raw DEK lives only in memory for this
/// app process's lifetime, so changing the PIN re-wraps the DEK instead of
/// re-encrypting every record.
///
/// Biometric unlock does not independently derive this key (OS biometric
/// prompts are an identity assertion, not a key-derivation mechanism, same
/// constraint as web's WebAuthn) — it is only usable once the DEK is already
/// resident in memory from an earlier PIN unlock this session; see
/// pin_screen.dart, which only auto-offers biometric once [isUnlocked] (or
/// encryption was never configured at all).
const int kDekPbkdf2Iterations = 250000; // matches PBKDF2_ITERATIONS in src/utils/cryptoCommon.js
const String _kWrappedDekKey = 'encDekWrapped';
const int _kSaltBytes = 16;
const int _kIvBytes = 12;
const int _kDekBytes = 32;

Uint8List? _dek; // raw DEK bytes, in-memory only, for this app-process session

Future<bool> isEncryptionConfigured() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(_kWrappedDekKey) != null;
}

bool isUnlocked() => _dek != null;

enc.Encrypter _gcmEncrypter(Uint8List keyBytes) =>
    enc.Encrypter(enc.AES(enc.Key(keyBytes), mode: enc.AESMode.gcm));

Uint8List _randomBytes(int length) {
  final rand = Random.secure();
  return Uint8List.fromList(List.generate(length, (_) => rand.nextInt(256)));
}

Future<void> _wrapDek(Uint8List dekBytes, String pin) async {
  final salt = _randomBytes(_kSaltBytes);
  final ivBytes = _randomBytes(_kIvBytes);
  final kek = pbkdf2(pin, salt, kDekPbkdf2Iterations, 32);
  final wrapped = _gcmEncrypter(kek).encryptBytes(dekBytes, iv: enc.IV(ivBytes));

  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    _kWrappedDekKey,
    jsonEncode({
      'salt': base64Encode(salt),
      'iv': base64Encode(ivBytes),
      'wrappedDek': wrapped.base64,
      'iterations': kDekPbkdf2Iterations,
    }),
  );
}

/// Generates a fresh DEK, wraps it under [pin], and holds it in memory.
Future<void> setupEncryption(String pin) async {
  final dekBytes = _randomBytes(_kDekBytes);
  await _wrapDek(dekBytes, pin);
  _dek = dekBytes;
}

/// Unwraps the stored DEK with [pin]. Returns false on failure (wrong PIN or
/// corrupted envelope) — [_dek] is left untouched in that case.
Future<bool> unlockEncryption(String pin) async {
  final prefs = await SharedPreferences.getInstance();
  final envelopeStr = prefs.getString(_kWrappedDekKey);
  if (envelopeStr == null) return false;
  try {
    final envelope = jsonDecode(envelopeStr) as Map<String, dynamic>;
    final salt = base64Decode(envelope['salt'] as String);
    final ivBytes = base64Decode(envelope['iv'] as String);
    final iterations = envelope['iterations'] as int;
    final kek = pbkdf2(pin, salt, iterations, 32);
    final plain = _gcmEncrypter(kek).decryptBytes(
      enc.Encrypted.fromBase64(envelope['wrappedDek'] as String),
      iv: enc.IV(ivBytes),
    );
    _dek = Uint8List.fromList(plain);
    return true;
  } catch (_) {
    return false;
  }
}

/// Re-wraps the already-resident DEK under a new PIN. Data itself is
/// untouched. Throws if the DEK isn't resident (caller must unlock first).
Future<void> rewrapEncryption(String newPin) async {
  final dek = _dek;
  if (dek == null) throw StateError('DEK not resident — cannot rewrap');
  await _wrapDek(dek, newPin);
}

void lockEncryption() {
  _dek?.fillRange(0, _dek!.length, 0);
  _dek = null;
}

Uint8List _requireDek() {
  final dek = _dek;
  if (dek == null) throw StateError('Data key is locked');
  return dek;
}

class EncryptedPayload {
  final String iv;
  final String ciphertext;
  const EncryptedPayload({required this.iv, required this.ciphertext});

  Map<String, Object?> toMap() => {'iv': iv, 'ciphertext': ciphertext};

  factory EncryptedPayload.fromMap(Map<String, Object?> map) => EncryptedPayload(
        iv: map['iv'] as String,
        ciphertext: map['ciphertext'] as String,
      );
}

EncryptedPayload encryptPayload(Map<String, Object?> obj) {
  final ivBytes = _randomBytes(_kIvBytes);
  final plaintext = utf8.encode(jsonEncode(obj));
  final cipher = _gcmEncrypter(_requireDek()).encryptBytes(plaintext, iv: enc.IV(ivBytes));
  return EncryptedPayload(iv: base64Encode(ivBytes), ciphertext: cipher.base64);
}

Map<String, Object?> decryptPayload(EncryptedPayload payload) {
  final plainBytes = _gcmEncrypter(_requireDek()).decryptBytes(
    enc.Encrypted.fromBase64(payload.ciphertext),
    iv: enc.IV(base64Decode(payload.iv)),
  );
  return jsonDecode(utf8.decode(plainBytes)) as Map<String, Object?>;
}

/// Disables encryption: must run while the DEK is still resident (i.e.
/// before the PIN/biometric settings themselves are cleared). Decrypts and
/// re-saves every transaction as plaintext, removes the wrapped-DEK
/// envelope, then locks. Mirrors web's `disableEncryptionAndDecryptAll`
/// (src/utils/dataKey.js) — see confirmAndDisablePin in pin_setup_screen.dart
/// for the call site, which owns fetching/re-saving transactions since that
/// needs the repository, not anything this file should depend on.
Future<void> clearWrappedDek() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(_kWrappedDekKey);
}
