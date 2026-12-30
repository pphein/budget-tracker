import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../models/app_settings.dart';
import '../../providers/repo_providers.dart';
import '../../providers/security_provider.dart';
import '../../providers/settings_provider.dart';
import '../../utils/data_key.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/toast.dart';
import '../../widgets/security/pin_pad.dart';

const Map<String, Map<String, String>> _strings = {
  'en': {
    'setPinTitle': 'Set PIN',
    'changePinTitle': 'Change PIN',
    'enterCurrentPin': 'Enter current PIN',
    'setNewPin': 'Set a new PIN',
    'enterNewPin': 'Enter new PIN',
    'confirmNewPin': 'Confirm new PIN',
    'incorrectPin': 'Incorrect PIN',
    'pinsDontMatch': "PINs don't match — try again",
    'digits': 'digits',
    'pinSetToast': 'PIN set',
    'pinChangedToast': 'PIN changed',
    'disablePinTitle': 'Disable PIN lock?',
    'disablePinMessage': 'The app will no longer require a PIN or biometric to open. You can turn it back on anytime in Settings.',
    'disable': 'Disable',
    'biometricUnavailable': 'Biometric authentication is not available on this device',
    'biometricFailed': 'Could not register biometric unlock on this device',
    'confirmBiometric': 'Confirm to enable biometric unlock',
    'cannotDisableLocked': 'Could not disable PIN lock — try unlocking the app again first',
  },
  'my': {
    'setPinTitle': 'ပင်နံပါတ် သတ်မှတ်ရန်',
    'changePinTitle': 'ပင်နံပါတ် ပြောင်းရန်',
    'enterCurrentPin': 'လက်ရှိပင်နံပါတ် ထည့်ပါ',
    'setNewPin': 'ပင်နံပါတ်အသစ် သတ်မှတ်ပါ',
    'enterNewPin': 'ပင်နံပါတ်အသစ် ထည့်ပါ',
    'confirmNewPin': 'ပင်နံပါတ်အသစ် ထပ်မံအတည်ပြုပါ',
    'incorrectPin': 'ပင်နံပါတ် မှားနေသည်',
    'pinsDontMatch': 'ပင်နံပါတ်များ မတူပါ — ထပ်စမ်းပါ',
    'digits': 'လုံး',
    'pinSetToast': 'ပင်နံပါတ် သတ်မှတ်ပြီးပါပြီ',
    'pinChangedToast': 'ပင်နံပါတ် ပြောင်းပြီးပါပြီ',
    'disablePinTitle': 'ပင်နံပါတ် ပိတ်မည်လား?',
    'disablePinMessage': 'အက်ပ်ဖွင့်ရန် ပင်နံပါတ် (သို့) ဇီဝမက်ထရစ် မလိုတော့ပါ။ Settings တွင် ပြန်ဖွင့်နိုင်ပါသည်။',
    'disable': 'ပိတ်မည်',
    'biometricUnavailable': 'ဤစက်တွင် ဇီဝမက်ထရစ် အထောက်အထားစိစစ်ခြင်း မရရှိနိုင်ပါ',
    'biometricFailed': 'ဤစက်ပေါ်တွင် ဇီဝမက်ထရစ် မှတ်ပုံတင်၍မရပါ',
    'confirmBiometric': 'ဇီဝမက်ထရစ်ဖြင့် ဖွင့်ရန် အတည်ပြုပါ',
    'cannotDisableLocked': 'ပင်နံပါတ် ပိတ်၍မရပါ — အက်ပ်ကို ထပ်မံဖွင့်ကြည့်ပါ',
  },
};

String _t(WidgetRef ref, String key) {
  final lang = ref.read(languageProvider).valueOrNull ?? 'en';
  return _strings[lang]?[key] ?? _strings['en']![key] ?? key;
}

enum PinSetupMode { setup, change }

enum _Step { verify, enter, confirm }

/// Set-a-new-PIN / change-PIN screen (enter, confirm — plus a verify step
/// first when changing an existing PIN). Push with e.g.:
///
/// ```dart
/// final didSet = await Navigator.of(context).push<bool>(
///   MaterialPageRoute(builder: (_) => const PinSetupScreen()),
/// );
/// ```
///
/// Pass `mode: PinSetupMode.change` to require the current PIN first.
/// Pops `true` on success, `false`/null if cancelled. Mirrors
/// PinSetupModal.js.
class PinSetupScreen extends ConsumerStatefulWidget {
  final PinSetupMode mode;

  const PinSetupScreen({super.key, this.mode = PinSetupMode.setup});

  @override
  ConsumerState<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends ConsumerState<PinSetupScreen> {
  late _Step _step = widget.mode == PinSetupMode.change ? _Step.verify : _Step.enter;
  String _digits = '';
  String _newPin = '';
  String _error = '';
  bool _shake = false;
  bool _saving = false;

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
    if (_saving) return;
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

    if (_step == _Step.verify) {
      final ok = await ref.read(securitySettingsProvider.notifier).attemptUnlock(next);
      if (!mounted) return;
      if (ok) {
        setState(() {
          _step = _Step.enter;
          _digits = '';
          _error = '';
        });
      } else {
        _triggerShake(_t(ref, 'incorrectPin'));
      }
      return;
    }

    if (_step == _Step.enter) {
      setState(() {
        _newPin = next;
        _step = _Step.confirm;
        _digits = '';
        _error = '';
      });
      return;
    }

    // confirm step
    if (next == _newPin) {
      setState(() => _saving = true);
      await ref.read(securitySettingsProvider.notifier).setupPin(next);
      // Treat "change PIN" as a fresh setup if encryption was never actually
      // configured yet (e.g. a PIN enabled by a build of this app that
      // predates encryption support) — `rewrapEncryption` requires a
      // resident DEK that was never created for that case.
      final needsFreshSetup = widget.mode == PinSetupMode.setup || !await isEncryptionConfigured();
      if (needsFreshSetup) {
        await setupEncryption(next);
        // Migrate any pre-existing plaintext transactions — re-saving each
        // through the now-encryption-aware write path encrypts it. Matches
        // web's PinSetupModal.js (`existing.map((t) => editTransaction(t.id, {}))`).
        final existing = await ref.read(transactionsRepositoryProvider).getAll(includeDeleted: true);
        for (final txn in existing) {
          await ref.read(transactionsRepositoryProvider).edit(txn.id!, txn);
        }
      } else {
        await rewrapEncryption(next);
      }
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(
        context,
        _t(ref, widget.mode == PinSetupMode.setup ? 'pinSetToast' : 'pinChangedToast'),
      );
      Navigator.of(context).pop(true);
    } else {
      _triggerShake(_t(ref, 'pinsDontMatch'));
      setState(() {
        _step = _Step.enter;
        _newPin = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titles = {
      _Step.verify: _t(ref, 'enterCurrentPin'),
      _Step.enter: widget.mode == PinSetupMode.setup ? _t(ref, 'setNewPin') : _t(ref, 'enterNewPin'),
      _Step.confirm: _t(ref, 'confirmNewPin'),
    };
    final stepIndex = {
      _Step.verify: 0,
      _Step.enter: widget.mode == PinSetupMode.change ? 1 : 0,
      _Step.confirm: widget.mode == PinSetupMode.change ? 2 : 1,
    };
    final totalSteps = widget.mode == PinSetupMode.change ? 3 : 2;
    final keypadLayout =
        ref.watch(securitySettingsProvider).valueOrNull?.keypadLayout ?? KeypadLayout.ordered;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.mode == PinSetupMode.setup ? _t(ref, 'setPinTitle') : _t(ref, 'changePinTitle'),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: List.generate(totalSteps, (i) {
                final active = i <= stepIndex[_step]!;
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    height: 4,
                    decoration: BoxDecoration(
                      color: active
                          ? theme.colorScheme.primary
                          : theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
            ),
          ),
          Expanded(
            child: Center(
              child: PinPad(
                digits: _digits,
                onKey: _handleKey,
                shake: _shake,
                error: _error.isEmpty ? null : _error,
                title: titles[_step],
                subtitle: '$kPinLength ${_t(ref, 'digits')}',
                disabled: _saving,
                keypadLayout: keypadLayout,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Helpers a Settings screen can call into directly, without pushing the
// full PinSetupScreen — mirrors the biometric toggle and the
// confirmDisablePinNow flow in SettingsModal.js.
// ─────────────────────────────────────────────────────────────────────────

/// Prompts a biometric check (Face/Touch ID / fingerprint) and, on success,
/// marks biometric unlock enabled so the lock screen will offer it. Returns
/// false (and leaves the setting untouched) if the device doesn't support
/// biometrics or the user cancels/fails the prompt.
Future<bool> registerBiometricUnlock(BuildContext context, WidgetRef ref) async {
  final localAuth = LocalAuthentication();
  try {
    final supported = await localAuth.isDeviceSupported();
    final canCheck = await localAuth.canCheckBiometrics;
    if (!supported || !canCheck) {
      if (context.mounted) showToast(context, _t(ref, 'biometricUnavailable'), isError: true);
      return false;
    }
    final ok = await localAuth.authenticate(
      localizedReason: _t(ref, 'confirmBiometric'),
      options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
    );
    if (!ok) return false;
    final current = ref.read(securitySettingsProvider).valueOrNull ?? const SecuritySettings();
    await ref.read(securitySettingsProvider.notifier).save(current.copyWith(biometricEnabled: true));
    return true;
  } catch (_) {
    if (context.mounted) showToast(context, _t(ref, 'biometricFailed'), isError: true);
    return false;
  }
}

/// Turns biometric unlock back off. No confirmation needed — PIN remains
/// the fallback either way, unlike disabling PIN entirely.
Future<void> disableBiometricUnlock(WidgetRef ref) async {
  final current = ref.read(securitySettingsProvider).valueOrNull;
  if (current == null) return;
  await ref.read(securitySettingsProvider.notifier).save(current.copyWith(biometricEnabled: false));
}

/// Shows an "are you sure" dialog — disabling PIN removes the lock screen
/// entirely — and, if confirmed, disables both PIN and biometric unlock and
/// decrypts transaction data back to plaintext. Mirrors SettingsModal.js's
/// confirmDisablePinNow + dataKey.js's `disableEncryptionAndDecryptAll`.
/// Returns true if the user confirmed and PIN was disabled.
Future<bool> confirmAndDisablePin(BuildContext context, WidgetRef ref) async {
  final confirmed = await showConfirmDialog(
    context,
    title: _t(ref, 'disablePinTitle'),
    message: _t(ref, 'disablePinMessage'),
    confirmLabel: _t(ref, 'disable'),
    danger: true,
  );
  if (!confirmed) return false;

  if (await isEncryptionConfigured()) {
    if (!isUnlocked()) {
      // Shouldn't happen in practice — reaching Settings requires an earlier
      // successful unlock this session, which leaves the DEK resident. Bail
      // rather than silently orphaning encrypted data we can't decrypt.
      if (context.mounted) showToast(context, _t(ref, 'cannotDisableLocked'), isError: true);
      return false;
    }
    final repo = ref.read(transactionsRepositoryProvider);
    final existing = await repo.getAll(includeDeleted: true); // decrypted, DEK still resident
    await clearWrappedDek(); // isEncryptionConfigured() now false
    for (final txn in existing) {
      await repo.edit(txn.id!, txn); // re-saved as plaintext, stale `enc` cleared
    }
    lockEncryption();
  }

  await ref.read(securitySettingsProvider.notifier).disablePin();
  await disableBiometricUnlock(ref);
  return true;
}
