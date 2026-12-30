import 'package:shared_preferences/shared_preferences.dart';

import '../../models/app_settings.dart';

/// Thin wrapper over SharedPreferences for all scalar app settings: feature
/// flags, appearance, tax config, and non-sensitive security toggles. PIN
/// hash/salt live here too (not in secure storage) since the real secret —
/// the derived key material — never leaves memory; see [PinRepository].
class SettingsRepository {
  static const _kFeatureFlags = 'featureFlags';
  static const _kColorTheme = 'colorTheme';
  static const _kDarkMode = 'darkMode';
  static const _kLanguage = 'language';
  static const _kGoldApiKey = 'goldApiKey';
  static const _kTaxEnabled = 'taxEnabled';
  static const _kTaxCountry = 'taxCountry';
  static const _kPinEnabled = 'pinEnabled';
  static const _kPinHash = 'pinHash';
  static const _kPinSalt = 'pinSalt';
  static const _kLockTimeout = 'lockTimeoutMinutes';
  static const _kKeypadLayout = 'keypadLayout';
  static const _kBiometricEnabled = 'biometricEnabled';
  static const _kPinFailCount = 'pinFailCount';
  static const _kPinLockoutUntil = 'pinLockoutUntil';
  static const _kWorldGoldPrice = 'worldGoldPrice';
  static const _kMyanmarGoldPrice = 'myanmarGoldPrice';
  static const _kShowGoldBar = 'showGoldBar';
  static const _kShowExchangeBar = 'showExchangeBar';

  Future<FeatureFlags> getFeatureFlags() async {
    final prefs = await SharedPreferences.getInstance();
    final map = <String, bool>{};
    for (final key in const FeatureFlags().toMap().keys) {
      final v = prefs.getBool('$_kFeatureFlags.$key');
      if (v != null) map[key] = v;
    }
    return FeatureFlags.fromMap(map);
  }

  Future<void> setFeatureFlag(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_kFeatureFlags.$key', value);
  }

  Future<String> getColorTheme() async =>
      (await SharedPreferences.getInstance()).getString(_kColorTheme) ?? 'blue';

  Future<void> setColorTheme(String id) async =>
      (await SharedPreferences.getInstance()).setString(_kColorTheme, id);

  Future<bool?> getDarkMode() async =>
      (await SharedPreferences.getInstance()).getBool(_kDarkMode);

  Future<void> setDarkMode(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(_kDarkMode, value);

  Future<String> getLanguage() async =>
      (await SharedPreferences.getInstance()).getString(_kLanguage) ?? 'en';

  Future<void> setLanguage(String lang) async =>
      (await SharedPreferences.getInstance()).setString(_kLanguage, lang);

  Future<String?> getGoldApiKey() async =>
      (await SharedPreferences.getInstance()).getString(_kGoldApiKey);

  Future<void> setGoldApiKey(String key) async =>
      (await SharedPreferences.getInstance()).setString(_kGoldApiKey, key);

  Future<TaxSettings> getTaxSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return TaxSettings(
      enabled: prefs.getBool(_kTaxEnabled) ?? false,
      country: prefs.getString(_kTaxCountry) ?? 'MM',
    );
  }

  Future<void> setTaxSettings(TaxSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kTaxEnabled, settings.enabled);
    await prefs.setString(_kTaxCountry, settings.country);
  }

  Future<SecuritySettings> getSecuritySettings() async {
    final prefs = await SharedPreferences.getInstance();
    return SecuritySettings(
      pinEnabled: prefs.getBool(_kPinEnabled) ?? false,
      pinHash: prefs.getString(_kPinHash),
      pinSalt: prefs.getString(_kPinSalt),
      lockTimeoutMinutes: prefs.getInt(_kLockTimeout) ?? 5,
      keypadLayout: prefs.getString(_kKeypadLayout) == 'randomized'
          ? KeypadLayout.randomized
          : KeypadLayout.ordered,
      biometricEnabled: prefs.getBool(_kBiometricEnabled) ?? false,
      pinFailCount: prefs.getInt(_kPinFailCount) ?? 0,
      pinLockoutUntil: prefs.getString(_kPinLockoutUntil),
    );
  }

  Future<void> saveSecuritySettings(SecuritySettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPinEnabled, s.pinEnabled);
    if (s.pinHash != null) await prefs.setString(_kPinHash, s.pinHash!);
    if (s.pinSalt != null) await prefs.setString(_kPinSalt, s.pinSalt!);
    await prefs.setInt(_kLockTimeout, s.lockTimeoutMinutes);
    await prefs.setString(_kKeypadLayout,
        s.keypadLayout == KeypadLayout.randomized ? 'randomized' : 'ordered');
    await prefs.setBool(_kBiometricEnabled, s.biometricEnabled);
    await prefs.setInt(_kPinFailCount, s.pinFailCount);
    if (s.pinLockoutUntil == null) {
      await prefs.remove(_kPinLockoutUntil);
    } else {
      await prefs.setString(_kPinLockoutUntil, s.pinLockoutUntil!);
    }
  }

  Future<void> clearPin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPinHash);
    await prefs.remove(_kPinSalt);
    await prefs.setBool(_kPinEnabled, false);
    await prefs.setBool(_kBiometricEnabled, false);
  }

  Future<double?> getWorldGoldPrice() async =>
      (await SharedPreferences.getInstance()).getDouble(_kWorldGoldPrice);

  Future<void> setWorldGoldPrice(double value) async =>
      (await SharedPreferences.getInstance()).setDouble(_kWorldGoldPrice, value);

  Future<double?> getMyanmarGoldPrice() async =>
      (await SharedPreferences.getInstance()).getDouble(_kMyanmarGoldPrice);

  Future<void> setMyanmarGoldPrice(double value) async =>
      (await SharedPreferences.getInstance()).setDouble(_kMyanmarGoldPrice, value);

  Future<bool> getShowGoldBar() async =>
      (await SharedPreferences.getInstance()).getBool(_kShowGoldBar) ?? true;

  Future<void> setShowGoldBar(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(_kShowGoldBar, value);

  Future<bool> getShowExchangeBar() async =>
      (await SharedPreferences.getInstance()).getBool(_kShowExchangeBar) ?? true;

  Future<void> setShowExchangeBar(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(_kShowExchangeBar, value);
}
