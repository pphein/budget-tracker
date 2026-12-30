import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../models/app_settings.dart';
import '../../providers/security_provider.dart';
import '../../providers/settings_provider.dart';
import '../../utils/data_key.dart';
import '../../widgets/security/pin_pad.dart';

/// Matches MAX_FREE_ATTEMPTS in the original app's src/utils/pin.js — after
/// this many consecutive failures, lockoutSecondsFor() kicks in.
const int _kMaxFreeAttempts = 5;

const Map<String, Map<String, String>> _strings = {
  'en': {
    'appName': 'Budget Tracker',
    'enterPin': 'Enter your PIN to continue',
    'lockedTryAgain': 'Locked — try again in',
    'useBiometric': 'Use Biometric',
    'checking': 'Checking…',
    'tooManyAttempts': 'Too many attempts',
    'incorrectPin': 'Incorrect PIN',
    'incorrectPinAttempts': 'Incorrect PIN — {n} attempts left',
    'incorrectPinAttempt': 'Incorrect PIN — 1 attempt left',
    'remainingBeforeLockout': 'remaining before lockout',
    'attempt': 'attempt',
    'attempts': 'attempts',
    'subtitle': '6-digit PIN',
  },
  'my': {
    'appName': 'Budget Tracker',
    'enterPin': 'ဆက်လက်အသုံးပြုရန် ပင်နံပါတ်ထည့်ပါ',
    'lockedTryAgain': 'ပိတ်ထားသည် — ထပ်စမ်းရန် အချိန်',
    'useBiometric': 'ဇီဝမက်ထရစ်သုံးရန်',
    'checking': 'စစ်ဆေးနေသည်…',
    'tooManyAttempts': 'ကြိမ်ဖန်များစွာ မှားနေပါပြီ',
    'incorrectPin': 'ပင်နံပါတ် မှားနေသည်',
    'incorrectPinAttempts': 'ပင်နံပါတ် မှား — {n} ကြိမ် ကျန်သည်',
    'incorrectPinAttempt': 'ပင်နံပါတ် မှား — ၁ ကြိမ် ကျန်သည်',
    'remainingBeforeLockout': 'ပိတ်မည့်အချိန်မတိုင်မီ ကျန်ရှိသည်',
    'attempt': 'ကြိမ်',
    'attempts': 'ကြိမ်',
    'subtitle': 'ပင်နံပါတ် ၆ လုံး',
  },
};

String _t(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _strings[lang]?[key] ?? _strings['en']![key] ?? key;
}

String _fmtDuration(int ms) {
  final totalSeconds = (ms / 1000).ceil();
  final m = totalSeconds ~/ 60;
  final s = totalSeconds % 60;
  return m > 0 ? '${m}m ${s}s' : '${s}s';
}

/// Full-screen app lock gate: PIN entry (with lockout countdown) plus an
/// optional biometric shortcut. Mirrors PinScreen.js. Shown from main.dart
/// whenever `security.pinEnabled && isLocked`; calls
/// `appLockProvider.notifier.unlock()` on success.
class PinScreen extends ConsumerStatefulWidget {
  const PinScreen({super.key});

  @override
  ConsumerState<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends ConsumerState<PinScreen> {
  final _localAuth = LocalAuthentication();

  String _digits = '';
  String _error = '';
  bool _shake = false;
  bool _checking = false;
  bool _biometricTrying = false;
  bool _autoBiometricTried = false;
  bool _deviceSupportsBiometric = false;
  // null = not yet checked; treated as "assume configured" (the safe default)
  // until we actually know, so biometric never auto-fires before we've
  // confirmed the DEK-residency requirement below.
  bool? _encryptionConfigured;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _checkBiometricSupport();
    isEncryptionConfigured().then((v) {
      if (mounted) setState(() => _encryptionConfigured = v);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _checkBiometricSupport() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (mounted) setState(() => _deviceSupportsBiometric = supported && canCheck);
    } catch (_) {
      if (mounted) setState(() => _deviceSupportsBiometric = false);
    }
  }

  void _ensureTicker(bool lockedOut) {
    if (lockedOut && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!lockedOut && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  int _remainingLockoutMs(SecuritySettings security) {
    if (security.pinLockoutUntil == null) return 0;
    final until = DateTime.tryParse(security.pinLockoutUntil!);
    if (until == null) return 0;
    final ms = until.difference(DateTime.now()).inMilliseconds;
    return ms > 0 ? ms : 0;
  }

  Future<void> _tryBiometric() async {
    if (_biometricTrying) return;
    setState(() => _biometricTrying = true);
    var ok = false;
    try {
      ok = await _localAuth.authenticate(
        localizedReason: _t(ref, 'enterPin'),
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _biometricTrying = false);
    if (ok) {
      ref.read(appLockProvider.notifier).unlock();
    }
  }

  void _triggerShake(String message) {
    setState(() {
      _shake = true;
      _error = message;
      _digits = '';
    });
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _shake = false);
    });
  }

  Future<void> _handleKey(String key) async {
    final security = ref.read(securitySettingsProvider).valueOrNull;
    if (security == null) return;
    if (_checking || _remainingLockoutMs(security) > 0) return;

    if (key == 'del') {
      setState(() {
        _digits = _digits.isEmpty ? '' : _digits.substring(0, _digits.length - 1);
        _error = '';
      });
      return;
    }
    if (_digits.length >= kPinLength) return;

    final next = _digits + key;
    setState(() => _digits = next);
    if (next.length != kPinLength) return;

    setState(() => _checking = true);
    final ok = await ref.read(securitySettingsProvider.notifier).attemptUnlock(next);
    if (ok && await isEncryptionConfigured()) {
      await unlockEncryption(next);
    }
    if (!mounted) return;
    setState(() => _checking = false);

    if (ok) {
      ref.read(appLockProvider.notifier).unlock();
      return;
    }

    final updated = ref.read(securitySettingsProvider).valueOrNull ?? security;
    final remainingMs = _remainingLockoutMs(updated);
    if (remainingMs > 0) {
      _triggerShake(_t(ref, 'tooManyAttempts'));
    } else {
      final left = _kMaxFreeAttempts - updated.pinFailCount;
      if (left <= 0) {
        _triggerShake(_t(ref, 'incorrectPin'));
      } else if (left == 1) {
        _triggerShake(_t(ref, 'incorrectPinAttempt'));
      } else {
        _triggerShake(_t(ref, 'incorrectPinAttempts').replaceFirst('{n}', '$left'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final securityAsync = ref.watch(securitySettingsProvider);

    return Scaffold(
      body: securityAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text('$e')),
        data: (security) {
          final remainingMs = _remainingLockoutMs(security);
          final isLockedOut = remainingMs > 0;
          _ensureTicker(isLockedOut);

          // Biometric can't independently derive the DEK (an OS biometric
          // prompt is an identity assertion, not a key-derivation mechanism —
          // same constraint web documents for WebAuthn), so it's only a safe
          // substitute for PIN entry once the DEK is already resident from an
          // earlier PIN unlock this session, or if encryption was never
          // configured at all.
          final biometricAvailable = security.biometricEnabled &&
              _deviceSupportsBiometric &&
              (_encryptionConfigured == false || isUnlocked());
          if (biometricAvailable && !isLockedOut && !_autoBiometricTried) {
            _autoBiometricTried = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _tryBiometric();
            });
          }

          final attemptsLeft = _kMaxFreeAttempts - security.pinFailCount;
          final warnAttempts = !isLockedOut && security.pinFailCount > 0 && attemptsLeft > 0;

          return SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_outline, size: 36, color: theme.colorScheme.primary),
                    const SizedBox(height: 12),
                    Text(
                      _t(ref, 'appName'),
                      style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isLockedOut
                          ? '${_t(ref, 'lockedTryAgain')} ${_fmtDuration(remainingMs)}'
                          : _t(ref, 'enterPin'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isLockedOut ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant,
                        fontWeight: isLockedOut ? FontWeight.w600 : FontWeight.normal,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    PinPad(
                      digits: _digits,
                      onKey: _handleKey,
                      shake: _shake,
                      error: isLockedOut ? null : (_error.isEmpty ? null : _error),
                      subtitle: _t(ref, 'subtitle'),
                      disabled: isLockedOut || _checking,
                      keypadLayout: security.keypadLayout,
                    ),
                    if (biometricAvailable && !isLockedOut) ...[
                      const SizedBox(height: 20),
                      OutlinedButton.icon(
                        onPressed: _biometricTrying ? null : _tryBiometric,
                        icon: const Icon(Icons.fingerprint),
                        label: Text(_biometricTrying ? _t(ref, 'checking') : _t(ref, 'useBiometric')),
                      ),
                    ],
                    if (warnAttempts) ...[
                      const SizedBox(height: 20),
                      Text(
                        '$attemptsLeft ${attemptsLeft == 1 ? _t(ref, 'attempt') : _t(ref, 'attempts')} '
                        '${_t(ref, 'remainingBeforeLockout')}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: attemptsLeft == 1 ? theme.colorScheme.error : Colors.amber.shade700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
