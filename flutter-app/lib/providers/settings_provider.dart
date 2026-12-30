import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_settings.dart';
import 'repo_providers.dart';

class FeatureFlagsNotifier extends AsyncNotifier<FeatureFlags> {
  @override
  Future<FeatureFlags> build() => ref.read(settingsRepositoryProvider).getFeatureFlags();

  Future<void> set(String key, bool value) async {
    await ref.read(settingsRepositoryProvider).setFeatureFlag(key, value);
    state = AsyncValue.data(await ref.read(settingsRepositoryProvider).getFeatureFlags());
  }
}

final featureFlagsProvider =
    AsyncNotifierProvider<FeatureFlagsNotifier, FeatureFlags>(FeatureFlagsNotifier.new);

class ColorThemeNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() => ref.read(settingsRepositoryProvider).getColorTheme();

  Future<void> set(String id) async {
    await ref.read(settingsRepositoryProvider).setColorTheme(id);
    state = AsyncValue.data(id);
  }
}

final colorThemeProvider =
    AsyncNotifierProvider<ColorThemeNotifier, String>(ColorThemeNotifier.new);

class DarkModeNotifier extends AsyncNotifier<bool?> {
  @override
  Future<bool?> build() => ref.read(settingsRepositoryProvider).getDarkMode();

  Future<void> set(bool value) async {
    await ref.read(settingsRepositoryProvider).setDarkMode(value);
    state = AsyncValue.data(value);
  }
}

/// null = follow system.
final darkModeProvider = AsyncNotifierProvider<DarkModeNotifier, bool?>(DarkModeNotifier.new);

class LanguageNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() => ref.read(settingsRepositoryProvider).getLanguage();

  Future<void> set(String lang) async {
    await ref.read(settingsRepositoryProvider).setLanguage(lang);
    state = AsyncValue.data(lang);
  }
}

final languageProvider =
    AsyncNotifierProvider<LanguageNotifier, String>(LanguageNotifier.new);

class TaxSettingsNotifier extends AsyncNotifier<TaxSettings> {
  @override
  Future<TaxSettings> build() => ref.read(settingsRepositoryProvider).getTaxSettings();

  Future<void> set(TaxSettings settings) async {
    await ref.read(settingsRepositoryProvider).setTaxSettings(settings);
    state = AsyncValue.data(settings);
  }
}

final taxSettingsProvider =
    AsyncNotifierProvider<TaxSettingsNotifier, TaxSettings>(TaxSettingsNotifier.new);

class GoldApiKeyNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() => ref.read(settingsRepositoryProvider).getGoldApiKey();

  Future<void> set(String key) async {
    await ref.read(settingsRepositoryProvider).setGoldApiKey(key);
    state = AsyncValue.data(key);
  }
}

final goldApiKeyProvider =
    AsyncNotifierProvider<GoldApiKeyNotifier, String?>(GoldApiKeyNotifier.new);

final showGoldBarProvider = FutureProvider((ref) =>
    ref.read(settingsRepositoryProvider).getShowGoldBar());
final showExchangeBarProvider = FutureProvider((ref) =>
    ref.read(settingsRepositoryProvider).getShowExchangeBar());
