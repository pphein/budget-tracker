import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_settings.dart';
import '../utils/pin.dart';
import 'repo_providers.dart';

class SecuritySettingsNotifier extends AsyncNotifier<SecuritySettings> {
  @override
  Future<SecuritySettings> build() => ref.read(settingsRepositoryProvider).getSecuritySettings();

  Future<void> save(SecuritySettings settings) async {
    await ref.read(settingsRepositoryProvider).saveSecuritySettings(settings);
    state = AsyncValue.data(settings);
  }

  Future<void> setupPin(String pin) async {
    final salt = generateSaltBase64();
    final hash = hashPin(pin, salt);
    final current = state.valueOrNull ?? const SecuritySettings();
    await save(current.copyWith(pinEnabled: true, pinHash: hash, pinSalt: salt));
  }

  Future<void> disablePin() async {
    await ref.read(settingsRepositoryProvider).clearPin();
    state = AsyncValue.data(await ref.read(settingsRepositoryProvider).getSecuritySettings());
  }

  Future<bool> attemptUnlock(String pin) async {
    final settings = state.valueOrNull;
    if (settings?.pinHash == null || settings?.pinSalt == null) return false;
    final ok = verifyPin(pin, settings!.pinSalt!, settings.pinHash!);
    if (ok) {
      await save(settings.copyWith(pinFailCount: 0, clearLockout: true));
    } else {
      final failCount = settings.pinFailCount + 1;
      final lockSeconds = lockoutSecondsFor(failCount);
      await save(settings.copyWith(
        pinFailCount: failCount,
        pinLockoutUntil: lockSeconds > 0
            ? DateTime.now().add(Duration(seconds: lockSeconds)).toIso8601String()
            : null,
      ));
    }
    return ok;
  }
}

final securitySettingsProvider =
    AsyncNotifierProvider<SecuritySettingsNotifier, SecuritySettings>(
        SecuritySettingsNotifier.new);

/// Whether the lock screen should currently be shown. Starts true whenever
/// PIN is enabled; [AppLockNotifier.unlock] flips it after a correct PIN or
/// biometric check.
class AppLockNotifier extends StateNotifier<bool> {
  // Defaults to locked; harmless when PIN is disabled since callers gate on
  // `security.pinEnabled && isLocked` together.
  AppLockNotifier() : super(true);

  DateTime lastActive = DateTime.now();

  void lock() => state = true;
  void unlock() {
    state = false;
    recordActivity();
  }

  void recordActivity() => lastActive = DateTime.now();

  void lockIfTimedOut({required bool pinEnabled, required int lockTimeoutMinutes}) {
    if (shouldAutoLock(
        pinEnabled: pinEnabled, lockTimeoutMinutes: lockTimeoutMinutes, lastActive: lastActive)) {
      lock();
    }
  }
}

final appLockProvider = StateNotifierProvider<AppLockNotifier, bool>((ref) => AppLockNotifier());
