import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../i18n/t.dart';
import '../../models/app_settings.dart';
import '../../providers/security_provider.dart';
import '../../providers/settings_provider.dart';
import '../../utils/color_theme.dart';
import '../../widgets/common/dropdown_picker.dart';
import '../../widgets/settings/market_data_settings_section.dart';
import '../accounts/accounts_screen.dart';
import '../backup/backup_export_screen.dart';
import '../backup/backup_restore_screen.dart';
import '../budget/budget_limits_screen.dart';
import '../budget/envelope_budget_screen.dart';
import '../debts/debts_screen.dart';
import '../networth/net_worth_screen.dart';
import '../qr/qr_import_screen.dart';
import '../qr/qr_share_screen.dart';
import '../recurring/recurring_screen.dart';
import '../reminders/reminders_screen.dart';
import '../savings/savings_goals_screen.dart';
import '../security/pin_setup_screen.dart';
import '../tags/tags_management_screen.dart';
import '../templates/templates_screen.dart';
import '../trash/trash_screen.dart';

/// Local i18n for strings not already in lib/i18n/strings.dart (that file is
/// owned by another concurrent batch) — same terse en/my shape as tr().
const Map<String, Map<String, String>> _kStrings = {
  'en': {
    'dashboardWidgets': 'Dashboard Widgets',
    'organizeFind': 'Organize & Find',
    'fasterEntry': 'Faster Entry',
    'budgeting': 'Budgeting',
    'scanningImport': 'Scanning & Import',
    'recurring': 'Recurring Transactions',
    'recurringHint': 'Automate repeating income/expense entries',
    'templates': 'Quick-Add Templates',
    'templatesHint': 'One-tap buttons for common entries',
    'quickAddHint': 'Parse "coffee 3000" style text into a transaction',
    'split': 'Split Transaction',
    'splitHint': 'Divide one payment across multiple categories',
    'envelopes': 'Envelope Budgeting',
    'envelopesHint': 'Zero-based monthly allocation per category',
    'budgetLimits': 'Budget Limits',
    'budgetLimitsHint': 'Set a monthly spending cap per category',
    'debtsHint': 'Track loans and repayment progress',
    'netWorthHint': 'Accounts + assets − debts',
    'savingsGoals': 'Savings Goals',
    'savingsGoalsHint': 'Track progress toward savings targets',
    'remindersHint': 'Upcoming bill due-date alerts',
    'search': 'Search',
    'searchHint': 'Search box on income/expense lists',
    'tagFilter': 'Tag Filter',
    'tagFilterHint': 'Multi-select category filter on lists',
    'reconciliation': 'Mark Cleared',
    'reconciliationHint': 'Mark transactions as cleared/reconciled',
    'receiptScan': 'Receipt Scanning (OCR)',
    'receiptScanHint': 'Scan receipts/statements to bulk-import',
    'csvImport': 'CSV Import',
    'csvImportHint': 'Import transactions from a CSV file',
    'qrImport': 'Import via QR',
    'qrImportHint': 'Quick-add a button to scan or paste income/expense shared from another device',
    'healthScoreHint': 'Composite score on the Balance tab',
    'incomeStability': 'Income Stability',
    'incomeStabilityHint': 'How consistent your income is month to month',
    'savingsRate': 'Savings Rate',
    'savingsRateHint': 'Percent of income saved each month',
    'tagTrend': 'Category Trend Chart',
    'tagTrendHint': '12-month line chart per category',
    'tagHeatmap': 'Category Heatmap',
    'tagHeatmapHint': 'Category x month spending heatmap',
    'cashFlowCalendar': 'Cash Flow Calendar',
    'cashFlowCalendarHint': 'Month-grid of daily net flow',
    'monthComparison': 'Month Comparison',
    'monthComparisonHint': 'Compare this month vs. last month',
    'recurringVsOneOff': 'Recurring vs. One-off',
    'recurringVsOneOffHint': 'Split spending by recurring vs. one-off',
    'habits': 'Spending Habits',
    'habitsHint': 'Day-of-week / time-of-day spending patterns',
    'minutes': 'minutes',
    'never': 'Never',
    'openScreen': 'Open',
    'disablePinTitle': 'Disable PIN lock?',
    'disablePinMessage': 'The app will no longer require a PIN to open.',
    'biometricUnavailable': 'Biometrics are not available on this device.',
  },
  'my': {
    'dashboardWidgets': 'ဒက်ရှ်ဘုတ် widget များ',
    'organizeFind': 'စုစည်း/ရှာဖွေခြင်း',
    'fasterEntry': 'မြန်ဆန်သော ထည့်သွင်းမှု',
    'budgeting': 'ဘတ်ဂျက်ချမှတ်ခြင်း',
    'scanningImport': 'စကင်န် & ထည့်သွင်းခြင်း',
    'recurring': 'ထပ်ခါထပ်ခါ ငွေစာရင်းများ',
    'recurringHint': 'ပုံမှန်ဝင်ငွေ/ထွက်ငွေများကို အော်တို ထည့်ပါ',
    'templates': 'လျင်မြန်ထည့်ရန် ပုံစံများ',
    'templatesHint': 'အသုံးများသော ငွေစာရင်းများအတွက် တစ်ချက်နှိပ် ခလုတ်',
    'quickAddHint': '"ကော်ဖီ 3000" ကဲ့သို့ စာသားကို ငွေစာရင်းအဖြစ် ပြောင်းသည်',
    'split': 'ငွေပေးချေမှု ခွဲမည်',
    'splitHint': 'ငွေပေးချေမှုတစ်ခုကို အမျိုးအစားများစွာသို့ ခွဲဝေမည်',
    'envelopes': 'ထုတ်ငွေ အိတ် ဘတ်ဂျက်',
    'envelopesHint': 'အမျိုးအစားတစ်ခုချင်းစီ လစဉ် သတ်မှတ်ချက်',
    'budgetLimits': 'ဘတ်ဂျက် ကန့်သတ်ချက်',
    'budgetLimitsHint': 'အမျိုးအစားတစ်ခုချင်းစီအတွက် လစဉ် ကုန်ကျစရိတ် အများဆုံး',
    'debtsHint': 'ချေးငွေများနှင့် ပြန်ဆပ်မှု တိုးတက်မှု ခြေရာခံပါ',
    'netWorthHint': 'အကောင့် + ပိုင်ဆိုင်မှု − ကြွေးမြီ',
    'savingsGoals': 'စုငွေ ပန်းတိုင်များ',
    'savingsGoalsHint': 'စုငွေ ပန်းတိုင်သို့ တိုးတက်မှု ခြေရာခံပါ',
    'remindersHint': 'ကုန်ဆုံးမည့် ဘေလ်များ သတိပေးချက်',
    'search': 'ရှာဖွေခြင်း',
    'searchHint': 'ဝင်ငွေ/ထွက်ငွေ စာရင်းများတွင် ရှာဖွေရေးအကွက်',
    'tagFilter': 'အမျိုးအစား စစ်ထုတ်ခြင်း',
    'tagFilterHint': 'စာရင်းများတွင် အမျိုးအစားများစွာ ရွေးချယ်စစ်ထုတ်ခြင်း',
    'reconciliation': 'ရှင်းလင်းပြီးဟု မှတ်သားခြင်း',
    'reconciliationHint': 'ငွေစာရင်းများကို ရှင်းလင်းပြီးဟု မှတ်သားပါ',
    'receiptScan': 'ဘောက်ချာ စကင်န် (OCR)',
    'receiptScanHint': 'ဘောက်ချာ/စာရင်းများကို စကင်န်ဖတ်ပြီး အများအပြား ထည့်ပါ',
    'csvImport': 'CSV ထည့်သွင်းခြင်း',
    'csvImportHint': 'CSV ဖိုင်မှ ငွေစာရင်းများ ထည့်သွင်းပါ',
    'qrImport': 'QR မှတဆင့် ထည့်သွင်းခြင်း',
    'qrImportHint': 'အခြားစက်မှ မျှဝေထားသော ဝင်ငွေ/အသုံးစရိတ်ကို စကင်ဖတ် သို့မဟုတ် ကူးထည့်ရန် ခလုတ်တစ်ခု',
    'healthScoreHint': 'လက်ကျန် စာမျက်နှာတွင် ပေါင်းစပ်အမှတ်',
    'incomeStability': 'ဝင်ငွေ တည်ငြိမ်မှု',
    'incomeStabilityHint': 'လစဉ် ဝင်ငွေ မည်မျှ တည်ငြိမ်သည်ကို ပြသည်',
    'savingsRate': 'စုငွေ နှုန်း',
    'savingsRateHint': 'လစဉ် စုဆောင်းနိုင်သော ဝင်ငွေရာခိုင်နှုန်း',
    'tagTrend': 'အမျိုးအစား လမ်းကြောင်း ဂရပ်',
    'tagTrendHint': 'အမျိုးအစားတစ်ခုချင်းစီ ၁၂လ လမ်းကြောင်းဂရပ်',
    'tagHeatmap': 'အမျိုးအစား Heatmap',
    'tagHeatmapHint': 'အမျိုးအစား x လ ကုန်ကျစရိတ် heatmap',
    'cashFlowCalendar': 'ငွေစီးဆင်းမှု ပြက္ခဒိန်',
    'cashFlowCalendarHint': 'နေ့စဉ် အသားတင်ငွေစီးဆင်းမှု လပြက္ခဒိန်',
    'monthComparison': 'လနှိုင်းယှဉ်ချက်',
    'monthComparisonHint': 'ယခုလနှင့် ပြီးခဲ့သည့်လကို နှိုင်းယှဉ်ပါ',
    'recurringVsOneOff': 'ထပ်ခါထပ်ခါ Vs တစ်ကြိမ်တည်း',
    'recurringVsOneOffHint': 'ထပ်ခါနှင့် တစ်ကြိမ်တည်း သုံးစွဲမှု ခွဲခြားပြသည်',
    'habits': 'သုံးစွဲမှု အလေ့အထများ',
    'habitsHint': 'ရက်သတ္တပတ်/အချိန် အလိုက် သုံးစွဲမှု ပုံစံများ',
    'minutes': 'မိနစ်',
    'never': 'ဘယ်တော့မှ မလုပ်ပါ',
    'openScreen': 'ဖွင့်မည်',
    'disablePinTitle': 'ပင်နံပါတ် လော့ခ်ကို ပိတ်မလား။',
    'disablePinMessage': 'အက်ပ်ဖွင့်ရန် ပင်နံပါတ် မလိုတော့ပါ။',
    'biometricUnavailable': 'ဒီစက်တွင် ဇီဝဗေဒအချက်အလက် မရရှိနိုင်ပါ။',
  },
};

String _lt(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _kStrings[lang]?[key] ?? _kStrings['en']![key] ?? key;
}

/// Full Settings screen — mirrors SettingsModal.js's Appearance / Add-ons /
/// Security / Data sections. One scrollable list; every add-on toggle reads
/// and writes featureFlagsProvider, and flags with a dedicated screen get a
/// chevron row to navigate there once enabled.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool? _biometricSupported;

  @override
  void initState() {
    super.initState();
    LocalAuthentication().isDeviceSupported().then((supported) {
      if (mounted) setState(() => _biometricSupported = supported);
    }).catchError((_) {
      if (mounted) setState(() => _biometricSupported = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final darkMode = ref.watch(darkModeProvider).valueOrNull;
    final colorTheme = ref.watch(colorThemeProvider).valueOrNull ?? 'blue';
    final language = ref.watch(languageProvider).valueOrNull ?? 'en';
    final flags = ref.watch(featureFlagsProvider).valueOrNull ?? const FeatureFlags();
    final security = ref.watch(securitySettingsProvider).valueOrNull ?? const SecuritySettings();

    void setFlag(String key, bool value) =>
        ref.read(featureFlagsProvider.notifier).set(key, value);

    Widget sectionHeader(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
          child: Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
          ),
        );

    Widget navRow({
      required IconData icon,
      required String title,
      String? subtitle,
      required VoidCallback onTap,
    }) =>
        ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        );

    Widget flagToggleWithNav({
      required String flagKey,
      required bool value,
      required String title,
      String? subtitle,
      Widget Function()? screenBuilder,
    }) =>
        Column(
          children: [
            SwitchListTile(
              title: Text(title),
              subtitle: subtitle == null ? null : Text(subtitle),
              value: value,
              onChanged: (v) => setFlag(flagKey, v),
            ),
            if (value && screenBuilder != null)
              Padding(
                padding: const EdgeInsets.only(left: 32),
                child: navRow(
                  icon: Icons.chevron_right,
                  title: _lt(ref, 'openScreen'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => screenBuilder()),
                  ),
                ),
              ),
          ],
        );

    return Scaffold(
      appBar: AppBar(title: Text(t(ref, 'settings.title'))),
      body: ListView(
        children: [
          // ── Appearance ──────────────────────────────────────────────
          sectionHeader(t(ref, 'settings.appearance')),
          SwitchListTile(
            secondary: Icon((darkMode ?? false) ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
            title: Text(t(ref, 'settings.darkMode')),
            value: darkMode ?? false,
            onChanged: (v) => ref.read(darkModeProvider.notifier).set(v),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(t(ref, 'settings.accentColor'),
                  style: Theme.of(context).textTheme.labelMedium),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 0.85,
              children: colorThemePresets.map((preset) {
                final active = preset.id == colorTheme;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => ref.read(colorThemeProvider.notifier).set(preset.id),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: active
                            ? Theme.of(context).colorScheme.onSurface
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(color: preset.seed, shape: BoxShape.circle),
                          child: active
                              ? const Icon(Icons.check, color: Colors.white, size: 16)
                              : null,
                        ),
                        const SizedBox(height: 4),
                        Text(preset.label, style: Theme.of(context).textTheme.labelSmall),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(t(ref, 'settings.language'),
                  style: Theme.of(context).textTheme.labelMedium),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'my', label: Text('မြန်မာ')),
              ],
              selected: {language},
              onSelectionChanged: (v) => ref.read(languageProvider.notifier).set(v.first),
            ),
          ),

          const Divider(height: 24),

          // ── Market data / tax (embedded section from another batch) ──
          const MarketDataSettingsSection(),

          const Divider(height: 24),

          // ── Add-ons ─────────────────────────────────────────────────
          sectionHeader(t(ref, 'settings.addons')),

          sectionHeader(_lt(ref, 'dashboardWidgets')),
          // Web has no flag for IncomeStability/SavingsRate/MonthComparison/
          // CashFlowCalendar/RecurringVsOneOff/Habits/TagTrend/TagHeatmap —
          // those cards render unconditionally (see balance_insights_section.dart).
          // `healthScore` is web's one real, gated dashboard-widget flag.
          SwitchListTile(
            title: Text(t(ref, 'settings.healthScore')),
            subtitle: Text(_lt(ref, 'healthScoreHint')),
            value: flags.healthScore,
            onChanged: (v) => setFlag('healthScore', v),
          ),

          sectionHeader(_lt(ref, 'organizeFind')),
          SwitchListTile(
            title: Text(_lt(ref, 'search')),
            subtitle: Text(_lt(ref, 'searchHint')),
            value: flags.search,
            onChanged: (v) => setFlag('search', v),
          ),
          SwitchListTile(
            title: Text(_lt(ref, 'tagFilter')),
            subtitle: Text(_lt(ref, 'tagFilterHint')),
            value: flags.tagFilter,
            onChanged: (v) => setFlag('tagFilter', v),
          ),
          navRow(
            icon: Icons.sell_outlined,
            title: t(ref, 'settings.manageTags'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TagsManagementScreen()),
            ),
          ),

          sectionHeader(t(ref, 'settings.accounts')),
          flagToggleWithNav(
            flagKey: 'accounts',
            value: flags.accounts,
            title: t(ref, 'settings.manageAccounts'),
            screenBuilder: () => const AccountsScreen(),
          ),
          SwitchListTile(
            title: Text(_lt(ref, 'reconciliation')),
            subtitle: Text(_lt(ref, 'reconciliationHint')),
            value: flags.reconciliation,
            onChanged: (v) => setFlag('reconciliation', v),
          ),

          sectionHeader(_lt(ref, 'fasterEntry')),
          SwitchListTile(
            title: Text(t(ref, 'settings.quickAdd')),
            subtitle: Text(_lt(ref, 'quickAddHint')),
            value: flags.quickAdd,
            onChanged: (v) => setFlag('quickAdd', v),
          ),
          SwitchListTile(
            title: Text(_lt(ref, 'split')),
            subtitle: Text(_lt(ref, 'splitHint')),
            value: flags.split,
            onChanged: (v) => setFlag('split', v),
          ),
          flagToggleWithNav(
            flagKey: 'templates',
            value: flags.templates,
            title: _lt(ref, 'templates'),
            subtitle: _lt(ref, 'templatesHint'),
            screenBuilder: () => const TemplatesScreen(),
          ),
          flagToggleWithNav(
            flagKey: 'recurring',
            value: flags.recurring,
            title: _lt(ref, 'recurring'),
            subtitle: _lt(ref, 'recurringHint'),
            screenBuilder: () => const RecurringScreen(),
          ),

          sectionHeader(_lt(ref, 'budgeting')),
          flagToggleWithNav(
            flagKey: 'budgetLimits',
            value: flags.budgetLimits,
            title: _lt(ref, 'budgetLimits'),
            subtitle: _lt(ref, 'budgetLimitsHint'),
            screenBuilder: () => const BudgetLimitsScreen(),
          ),
          flagToggleWithNav(
            flagKey: 'envelopes',
            value: flags.envelopes,
            title: _lt(ref, 'envelopes'),
            subtitle: _lt(ref, 'envelopesHint'),
            screenBuilder: () => const EnvelopeBudgetScreen(),
          ),
          flagToggleWithNav(
            flagKey: 'debts',
            value: flags.debts,
            title: t(ref, 'settings.debtTracker'),
            subtitle: _lt(ref, 'debtsHint'),
            screenBuilder: () => const DebtsScreen(),
          ),
          flagToggleWithNav(
            flagKey: 'netWorth',
            value: flags.netWorth,
            title: t(ref, 'settings.netWorth'),
            subtitle: _lt(ref, 'netWorthHint'),
            screenBuilder: () => const NetWorthScreen(),
          ),
          // Web has no flag for Savings Goals — always-available nav row,
          // matching the Reminders row below.
          navRow(
            icon: Icons.savings_outlined,
            title: _lt(ref, 'savingsGoals'),
            subtitle: _lt(ref, 'savingsGoalsHint'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SavingsGoalsScreen()),
            ),
          ),
          sectionHeader(_lt(ref, 'scanningImport')),
          SwitchListTile(
            title: Text(_lt(ref, 'receiptScan')),
            subtitle: Text(_lt(ref, 'receiptScanHint')),
            value: flags.receiptScan,
            onChanged: (v) => setFlag('receiptScan', v),
          ),
          SwitchListTile(
            title: Text(_lt(ref, 'csvImport')),
            subtitle: Text(_lt(ref, 'csvImportHint')),
            value: flags.csvImport,
            onChanged: (v) => setFlag('csvImport', v),
          ),
          SwitchListTile(
            title: Text(_lt(ref, 'qrImport')),
            subtitle: Text(_lt(ref, 'qrImportHint')),
            value: flags.qrImport,
            onChanged: (v) => setFlag('qrImport', v),
          ),

          // Standalone nav rows (always available, not gated by a toggle).
          navRow(
            icon: Icons.notifications_outlined,
            title: _navRemindersLabel(ref),
            subtitle: _lt(ref, 'remindersHint'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RemindersScreen()),
            ),
          ),

          const Divider(height: 24),

          // ── Security ────────────────────────────────────────────────
          sectionHeader(t(ref, 'settings.security')),
          SwitchListTile(
            title: Text(t(ref, 'settings.pinLock')),
            value: security.pinEnabled,
            onChanged: (v) async {
              if (v) {
                await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const PinSetupScreen()),
                );
              } else {
                await confirmAndDisablePin(context, ref);
              }
            },
          ),
          if (security.pinEnabled) ...[
            navRow(
              icon: Icons.password,
              title: t(ref, 'settings.changePin'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PinSetupScreen(mode: PinSetupMode.change),
                ),
              ),
            ),
            if (_biometricSupported == true)
              SwitchListTile(
                title: Text(t(ref, 'settings.biometricUnlock')),
                value: security.biometricEnabled,
                onChanged: (v) async {
                  if (v) {
                    await registerBiometricUnlock(context, ref);
                  } else {
                    await disableBiometricUnlock(ref);
                  }
                },
              ),
            ListTile(
              title: Text(t(ref, 'settings.autoLockAfter')),
              trailing: DropdownPicker<int>(
                value: security.lockTimeoutMinutes,
                options: const [0, 1, 5, 15, 30],
                labelOf: (m) => m == 0 ? _lt(ref, 'never') : '$m ${_lt(ref, 'minutes')}',
                onChanged: (m) => ref
                    .read(securitySettingsProvider.notifier)
                    .save(security.copyWith(lockTimeoutMinutes: m)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t(ref, 'settings.keypadLayout'),
                      style: Theme.of(context).textTheme.labelSmall),
                  const SizedBox(height: 6),
                  // Web's two labels ("Default"/"Randomized") are hardcoded
                  // English, not translated (SettingsModal.js's
                  // KEYPAD_LAYOUT_OPTIONS) — matched exactly, not invented
                  // translations for them.
                  SegmentedButton<KeypadLayout>(
                    segments: const [
                      ButtonSegment(value: KeypadLayout.ordered, label: Text('Default')),
                      ButtonSegment(value: KeypadLayout.randomized, label: Text('Randomized')),
                    ],
                    selected: {security.keypadLayout},
                    onSelectionChanged: (s) => ref
                        .read(securitySettingsProvider.notifier)
                        .save(security.copyWith(keypadLayout: s.first)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    security.keypadLayout == KeypadLayout.randomized
                        ? t(ref, 'settings.keypadLayoutRandomizedHint')
                        : t(ref, 'settings.keypadLayoutDefaultHint'),
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: Theme.of(context).colorScheme.outline),
                  ),
                ],
              ),
            ),
          ],

          const Divider(height: 24),

          // ── Data ────────────────────────────────────────────────────
          sectionHeader(t(ref, 'settings.data')),
          navRow(
            icon: Icons.backup_outlined,
            title: t(ref, 'settings.backupData'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BackupExportScreen()),
            ),
          ),
          navRow(
            icon: Icons.restore_outlined,
            title: t(ref, 'settings.restoreBackup'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BackupRestoreScreen()),
            ),
          ),
          navRow(
            icon: Icons.delete_outline,
            title: t(ref, 'settings.trash'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TrashScreen()),
            ),
          ),
          // Web has no persistent CSV-import nav row here — only the toggle
          // above (which surfaces a quick-action in the add-transaction
          // form). "Share Setup"/"Import Setup" ARE unconditional on web
          // (src/components/SettingsModal.js — no flag wraps them).
          navRow(
            icon: Icons.qr_code,
            title: t(ref, 'settings.shareSetup'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const QrShareScreen()),
            ),
          ),
          navRow(
            icon: Icons.qr_code_scanner,
            title: t(ref, 'settings.importSetup'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const QrImportScreen()),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  String _navRemindersLabel(WidgetRef ref) {
    // "Bill Reminders" isn't in strings.dart; reminders_screen.dart's own
    // local i18n owns that exact copy, so keep this row's label in sync
    // with a simple hardcoded-but-bilingual fallback here.
    final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
    return lang == 'my' ? 'ဘေလ် သတိပေးချက်များ' : 'Bill Reminders';
  }
}
