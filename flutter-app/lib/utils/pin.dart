import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const int kPbkdf2Iterations = 250000;
const int kDerivedKeyBytes = 32; // 256-bit

/// Escalating lockout durations (seconds) for the 5th, 6th, 7th, 8th and
/// 9th+ consecutive PIN failure.
const List<int> kLockoutDurationsSeconds = [30, 60, 120, 300, 900];

String generateSaltBase64() {
  final rand = Random.secure();
  final bytes = Uint8List.fromList(List.generate(16, (_) => rand.nextInt(256)));
  return base64Encode(bytes);
}

/// PBKDF2-HMAC-SHA256 implemented over `package:crypto`'s Hmac primitive.
Uint8List pbkdf2(String password, Uint8List salt, int iterations, int keyLenBytes) {
  final hmac = Hmac(sha256, utf8.encode(password));
  final hashLen = 32; // sha256 output size
  final numBlocks = (keyLenBytes / hashLen).ceil();
  final output = BytesBuilder();

  for (var blockIndex = 1; blockIndex <= numBlocks; blockIndex++) {
    final blockIndexBytes = ByteData(4)..setUint32(0, blockIndex, Endian.big);
    var u = hmac.convert([...salt, ...blockIndexBytes.buffer.asUint8List()]).bytes;
    var block = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < block.length; j++) {
        block[j] ^= u[j];
      }
    }
    output.add(block);
  }
  final result = output.toBytes();
  return result.sublist(0, keyLenBytes);
}

String hashPin(String pin, String saltBase64, {int iterations = kPbkdf2Iterations}) {
  final salt = base64Decode(saltBase64);
  final derived = pbkdf2(pin, salt, iterations, kDerivedKeyBytes);
  return base64Encode(derived);
}

bool verifyPin(String pin, String saltBase64, String expectedHashBase64,
    {int iterations = kPbkdf2Iterations}) {
  final actual = hashPin(pin, saltBase64, iterations: iterations);
  return _constantTimeEquals(actual, expectedHashBase64);
}

bool _constantTimeEquals(String a, String b) {
  if (a.length != b.length) return false;
  var result = 0;
  for (var i = 0; i < a.length; i++) {
    result |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return result == 0;
}

/// Seconds to lock out the user for, given the number of *consecutive*
/// failures just recorded (including this one). Returns 0 if not yet past
/// the free-attempt threshold (5 failures).
int lockoutSecondsFor(int failCount) {
  if (failCount < 5) return 0;
  final idx = (failCount - 5).clamp(0, kLockoutDurationsSeconds.length - 1);
  return kLockoutDurationsSeconds[idx];
}

bool shouldAutoLock({
  required bool pinEnabled,
  required int lockTimeoutMinutes,
  required DateTime lastActive,
}) {
  if (!pinEnabled || lockTimeoutMinutes == 0) return false;
  return DateTime.now().difference(lastActive) >
      Duration(minutes: lockTimeoutMinutes);
}
