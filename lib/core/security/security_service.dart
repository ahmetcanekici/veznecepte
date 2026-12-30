import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PinVerifyResult {
  final bool isValid;
  final bool isLockedOut;
  final int remainingLockSeconds;
  final int remainingAttempts;

  const PinVerifyResult({
    required this.isValid,
    this.isLockedOut = false,
    this.remainingLockSeconds = 0,
    this.remainingAttempts = 5,
  });
}

class SecurityService {
  static const String _kPinSalt = 'vc_sec_pin_salt_v2';
  static const String _kPinHash = 'vc_sec_pin_hash_v2';
  static const String _kLegacyPlainPin = 'vc_admin_pin';
  static const String _kFailedAttempts = 'vc_sec_pin_failed_count';
  static const String _kLockUntilMs = 'vc_sec_pin_lock_until_ms';

  static const int maxPinAttempts = 5;
  static const int lockoutDurationSeconds = 30;

  /// Ensures a salted SHA-256 PIN digest exists and wipes any legacy plaintext PIN key.
  static Future<void> ensureInitialized(SharedPreferences prefs) async {
    final existingSalt = prefs.getString(_kPinSalt);
    final existingHash = prefs.getString(_kPinHash);

    if (existingSalt != null &&
        existingSalt.isNotEmpty &&
        existingHash != null &&
        existingHash.isNotEmpty) {
      if (prefs.containsKey(_kLegacyPlainPin)) {
        await prefs.remove(_kLegacyPlainPin);
      }
      return;
    }

    final initialPin = prefs.getString(_kLegacyPlainPin) ?? '1234';
    await setNewPin(prefs, initialPin);
    if (prefs.containsKey(_kLegacyPlainPin)) {
      await prefs.remove(_kLegacyPlainPin);
    }
  }

  static Future<void> setNewPin(
    SharedPreferences prefs,
    String rawPin,
  ) async {
    final cleaned = rawPin.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(cleaned)) {
      throw ArgumentError('PIN must be exactly 4 digits');
    }
    final salt = _generateSecureSaltHex(16);
    final digest = _computeSha256Hex(salt, cleaned);
    await prefs.setString(_kPinSalt, salt);
    await prefs.setString(_kPinHash, digest);
    await prefs.setInt(_kFailedAttempts, 0);
    await prefs.remove(_kLockUntilMs);
  }

  static int getRemainingLockoutSeconds(SharedPreferences prefs) {
    final untilMs = prefs.getInt(_kLockUntilMs);
    if (untilMs == null) return 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs >= untilMs) return 0;
    return ((untilMs - nowMs) / 1000).ceil();
  }

  static Future<PinVerifyResult> verifyPin(
    SharedPreferences prefs,
    String candidatePin,
  ) async {
    await ensureInitialized(prefs);

    final lockRemaining = getRemainingLockoutSeconds(prefs);
    if (lockRemaining > 0) {
      return PinVerifyResult(
        isValid: false,
        isLockedOut: true,
        remainingLockSeconds: lockRemaining,
        remainingAttempts: 0,
      );
    }

    final salt = prefs.getString(_kPinSalt) ?? '';
    final expectedHash = prefs.getString(_kPinHash) ?? '';
    final candidateHash = _computeSha256Hex(salt, candidatePin.trim());

    if (_constantTimeEquals(expectedHash, candidateHash)) {
      await prefs.setInt(_kFailedAttempts, 0);
      await prefs.remove(_kLockUntilMs);
      return const PinVerifyResult(
        isValid: true,
        remainingAttempts: maxPinAttempts,
      );
    }

    final fails = (prefs.getInt(_kFailedAttempts) ?? 0) + 1;
    if (fails >= maxPinAttempts) {
      final lockUntil = DateTime.now().millisecondsSinceEpoch +
          (lockoutDurationSeconds * 1000);
      await prefs.setInt(_kLockUntilMs, lockUntil);
      await prefs.setInt(_kFailedAttempts, 0);
      return const PinVerifyResult(
        isValid: false,
        isLockedOut: true,
        remainingLockSeconds: lockoutDurationSeconds,
        remainingAttempts: 0,
      );
    }

    await prefs.setInt(_kFailedAttempts, fails);
    return PinVerifyResult(
      isValid: false,
      isLockedOut: false,
      remainingLockSeconds: 0,
      remainingAttempts: maxPinAttempts - fails,
    );
  }

  static String _generateSecureSaltHex(int byteLength) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String _computeSha256Hex(String salt, String pin) {
    final payload = utf8.encode('veznecepte_v2:$salt:$pin');
    return sha256.convert(payload).toString();
  }

  /// Constant-time string comparison to mitigate timing side-channel attacks.
  static bool _constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    if (aBytes.length != bBytes.length) return false;
    int diff = 0;
    for (int i = 0; i < aBytes.length; i++) {
      diff |= aBytes[i] ^ bBytes[i];
    }
    return diff == 0;
  }

  /// Sanitizes financial amounts against NaN, Infinity, negative or overflow attacks.
  static double sanitizePositiveAmount(
    double value, {
    double maxAllowed = 999999999.99,
  }) {
    if (value.isNaN || value.isInfinite || value < 0) {
      return 0.0;
    }
    final clamped = value > maxAllowed ? maxAllowed : value;
    return (clamped * 100.0).roundToDouble() / 100.0;
  }

  /// Neutralizes OWASP CSV Formula / DDE Injection payloads (`=`, `+`, `-`, `@`, `\t`, `\r`).
  static String sanitizeCsvFormulaText(String input) {
    final trimmedLeft = input.trimLeft();
    if (trimmedLeft.isEmpty) return input;
    const dangerousPrefixes = ['=', '+', '-', '@', '\t', '\r'];
    for (final prefix in dangerousPrefixes) {
      if (trimmedLeft.startsWith(prefix)) {
        return "'$input";
      }
    }
    return input;
  }
}
