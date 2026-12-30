import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/account.dart';
import '../../models/app_settings.dart';
import '../../models/asset.dart';
import '../../models/debt.dart';
import '../../models/recurring_rule.dart';
import '../../models/reminder.dart';
import '../../models/savings_goal.dart';
import '../../models/tag.dart';
import '../../models/template.dart';
import '../../models/transaction.dart';
import '../../providers/accounts_provider.dart';
import '../../providers/assets_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/debts_provider.dart';
import '../../providers/recurring_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/repo_providers.dart';
import '../../providers/savings_goals_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/templates_provider.dart';
import '../../providers/transactions_provider.dart';

/// Gathers everything a full backup should contain — tags, transactions
/// (including trashed ones), accounts, debts, assets, savings goals,
/// templates, recurring rules, reminders, budget limits, and the
/// user-authored settings (feature flags, appearance, tax, API key).
///
/// Deliberately excluded (device-local / disposable, mirrors the React
/// app's `backup.js`): PIN hash/salt/lockout state, biometric toggle,
/// storage-engine choice, and the world/Myanmar gold price caches.
Future<Map<String, Object?>> collectBackupData(WidgetRef ref) async {
  final tagsRepo = ref.read(tagsRepositoryProvider);
  final txnsRepo = ref.read(transactionsRepositoryProvider);
  final accountsRepo = ref.read(accountsRepositoryProvider);
  final debtsRepo = ref.read(debtsRepositoryProvider);
  final assetsRepo = ref.read(assetsRepositoryProvider);
  final goalsRepo = ref.read(savingsGoalsRepositoryProvider);
  final templatesRepo = ref.read(templatesRepositoryProvider);
  final recurringRepo = ref.read(recurringRepositoryProvider);
  final remindersRepo = ref.read(remindersRepositoryProvider);
  final budgetRepo = ref.read(budgetRepositoryProvider);
  final settingsRepo = ref.read(settingsRepositoryProvider);

  final tags = await tagsRepo.getAll();
  final txns = await txnsRepo.getAll(includeDeleted: true);
  final accounts = await accountsRepo.getAll();
  final debts = await debtsRepo.getAll();
  final assets = await assetsRepo.getAll();
  final goals = await goalsRepo.getAll();
  final templates = await templatesRepo.getAll();
  final recurring = await recurringRepo.getAll();
  final reminders = await remindersRepo.getAll();
  final budgetLimits = await budgetRepo.getLimits();
  final featureFlags = await settingsRepo.getFeatureFlags();
  final colorTheme = await settingsRepo.getColorTheme();
  final darkMode = await settingsRepo.getDarkMode();
  final language = await settingsRepo.getLanguage();
  final goldApiKey = await settingsRepo.getGoldApiKey();
  final taxSettings = await settingsRepo.getTaxSettings();
  final showGoldBar = await settingsRepo.getShowGoldBar();
  final showExchangeBar = await settingsRepo.getShowExchangeBar();

  return {
    'tags': tags.map((t) => t.toMap()).toList(),
    'transactions': txns.map((t) => t.toMap()).toList(),
    'accounts': accounts.map((a) => a.toMap()).toList(),
    'debts': debts.map((d) => d.toMap()).toList(),
    'assets': assets.map((a) => a.toMap()).toList(),
    'savingsGoals': goals.map((g) => g.toMap()).toList(),
    'templates': templates.map((t) => t.toMap()).toList(),
    'recurring': recurring.map((r) => r.toMap()).toList(),
    'reminders': reminders.map((r) => r.toMap()).toList(),
    'budgetLimits': budgetLimits,
    'featureFlags': featureFlags.toMap(),
    'colorTheme': colorTheme,
    'darkMode': darkMode,
    'language': language,
    'goldApiKey': goldApiKey,
    'taxEnabled': taxSettings.enabled,
    'taxCountry': taxSettings.country,
    'showGoldBar': showGoldBar,
    'showExchangeBar': showExchangeBar,
  };
}

List<Map<String, Object?>> _listOfMaps(Object? raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((m) => m.map((k, v) => MapEntry(k as String, v as Object?)))
      .toList();
}

/// Wipes every domain covered by [collectBackupData] and replaces it with
/// the contents of [data]. Restores accounts before transactions so
/// `accountId` references in restored transactions are always valid.
Future<void> restoreBackupData(WidgetRef ref, Map<String, Object?> data) async {
  final tagsRepo = ref.read(tagsRepositoryProvider);
  final txnsRepo = ref.read(transactionsRepositoryProvider);
  final accountsRepo = ref.read(accountsRepositoryProvider);
  final debtsRepo = ref.read(debtsRepositoryProvider);
  final assetsRepo = ref.read(assetsRepositoryProvider);
  final goalsRepo = ref.read(savingsGoalsRepositoryProvider);
  final templatesRepo = ref.read(templatesRepositoryProvider);
  final recurringRepo = ref.read(recurringRepositoryProvider);
  final remindersRepo = ref.read(remindersRepositoryProvider);
  final budgetRepo = ref.read(budgetRepositoryProvider);
  final settingsRepo = ref.read(settingsRepositoryProvider);

  // --- wipe existing data -------------------------------------------------
  await txnsRepo.clearAll();
  for (final a in await accountsRepo.getAll()) {
    await accountsRepo.delete(a.id);
  }
  await tagsRepo.clear();
  for (final d in await debtsRepo.getAll()) {
    await debtsRepo.delete(d.id!);
  }
  for (final a in await assetsRepo.getAll()) {
    await assetsRepo.delete(a.id!);
  }
  for (final g in await goalsRepo.getAll()) {
    await goalsRepo.delete(g.id!);
  }
  for (final tpl in await templatesRepo.getAll()) {
    await templatesRepo.delete(tpl.id!);
  }
  for (final r in await recurringRepo.getAll()) {
    await recurringRepo.delete(r.id!);
  }
  for (final r in await remindersRepo.getAll()) {
    await remindersRepo.delete(r.id!);
  }
  for (final tagName in (await budgetRepo.getLimits()).keys) {
    await budgetRepo.setLimit(tagName, null);
  }

  // --- re-create from the backup payload -----------------------------------
  for (final m in _listOfMaps(data['accounts'])) {
    await accountsRepo.add(Account.fromMap(m));
  }
  for (final m in _listOfMaps(data['tags'])) {
    await tagsRepo.add(Tag.fromMap(m));
  }
  for (final m in _listOfMaps(data['transactions'])) {
    await txnsRepo.add(Txn.fromMap(m));
  }
  for (final m in _listOfMaps(data['debts'])) {
    await debtsRepo.add(Debt.fromMap(m));
  }
  for (final m in _listOfMaps(data['assets'])) {
    await assetsRepo.add(Asset.fromMap(m));
  }
  for (final m in _listOfMaps(data['savingsGoals'])) {
    await goalsRepo.add(SavingsGoal.fromMap(m));
  }
  for (final m in _listOfMaps(data['templates'])) {
    await templatesRepo.add(TxnTemplate.fromMap(m));
  }
  for (final m in _listOfMaps(data['recurring'])) {
    await recurringRepo.add(RecurringRule.fromMap(m));
  }
  for (final m in _listOfMaps(data['reminders'])) {
    await remindersRepo.add(Reminder.fromMap(m));
  }

  final limits = data['budgetLimits'];
  if (limits is Map) {
    for (final entry in limits.entries) {
      final amount = entry.value;
      if (amount is num) {
        await budgetRepo.setLimit(entry.key as String, amount.toDouble());
      }
    }
  }

  final flags = data['featureFlags'];
  if (flags is Map) {
    for (final entry in flags.entries) {
      final value = entry.value;
      if (value is bool) {
        await settingsRepo.setFeatureFlag(entry.key as String, value);
      }
    }
  }
  final colorTheme = data['colorTheme'];
  if (colorTheme is String) await settingsRepo.setColorTheme(colorTheme);
  final darkMode = data['darkMode'];
  if (darkMode is bool) await settingsRepo.setDarkMode(darkMode);
  final language = data['language'];
  if (language is String) await settingsRepo.setLanguage(language);
  final goldApiKey = data['goldApiKey'];
  if (goldApiKey is String) await settingsRepo.setGoldApiKey(goldApiKey);
  await settingsRepo.setTaxSettings(TaxSettings(
    enabled: data['taxEnabled'] == true,
    country: (data['taxCountry'] as String?) ?? 'MM',
  ));
  final showGoldBar = data['showGoldBar'];
  if (showGoldBar is bool) await settingsRepo.setShowGoldBar(showGoldBar);
  final showExchangeBar = data['showExchangeBar'];
  if (showExchangeBar is bool) {
    await settingsRepo.setShowExchangeBar(showExchangeBar);
  }

  // --- refresh every provider that may be caching stale state --------------
  ref.invalidate(tagsProvider);
  ref.invalidate(transactionsProvider);
  ref.invalidate(trashedTransactionsProvider);
  ref.invalidate(accountsProvider);
  ref.invalidate(debtsProvider);
  ref.invalidate(assetsProvider);
  ref.invalidate(savingsGoalsProvider);
  ref.invalidate(templatesProvider);
  ref.invalidate(recurringProvider);
  ref.invalidate(remindersProvider);
  ref.invalidate(budgetLimitsProvider);
  ref.invalidate(featureFlagsProvider);
  ref.invalidate(colorThemeProvider);
  ref.invalidate(darkModeProvider);
  ref.invalidate(languageProvider);
  ref.invalidate(taxSettingsProvider);
  ref.invalidate(goldApiKeyProvider);
}
