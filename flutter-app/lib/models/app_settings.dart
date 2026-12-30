/// Feature add-on flags — mirrors the individually toggled feature flags in
/// the web app's Settings screen (`src/App.js`'s `featureX`/`showX` state).
/// Every flag here defaults to the same value web does (nearly all off —
/// this is an opt-in app). Cards with no web-side flag at all (SavingsGoals,
/// Reminders, IncomeStability, SavingsRate, TagTrend, TagHeatmap,
/// CashFlowCalendar, MonthComparison, RecurringVsOneOff, Habits) render
/// unconditionally and have no entry here — see balance_tab.dart.
class FeatureFlags {
  final bool recurring;
  final bool accounts;
  final bool envelopes;
  final bool budgetLimits;
  final bool debts;
  final bool netWorth;
  final bool templates;
  final bool quickAdd;
  final bool receiptScan;
  final bool csvImport;
  final bool qrImport;
  final bool search;
  final bool tagFilter;
  final bool healthScore;
  final bool reconciliation; // "cleared" marking
  final bool exchangeRate;
  final bool goldPrice;
  final bool oilPrice;
  final bool currencyConverter;
  final bool split;

  const FeatureFlags({
    this.recurring = false,
    this.accounts = false,
    this.envelopes = false,
    this.budgetLimits = false,
    this.debts = false,
    this.netWorth = false,
    this.templates = false,
    this.quickAdd = false,
    this.receiptScan = false,
    this.csvImport = false,
    this.qrImport = false,
    this.search = false,
    this.tagFilter = false,
    this.healthScore = false,
    this.reconciliation = false,
    this.exchangeRate = false,
    this.goldPrice = false,
    this.oilPrice = false,
    this.currencyConverter = false,
    this.split = false,
  });

  FeatureFlags copyWith(Map<String, bool> updates) {
    final map = toMap()..addAll(updates);
    return FeatureFlags.fromMap(map);
  }

  Map<String, bool> toMap() => {
        'recurring': recurring,
        'accounts': accounts,
        'envelopes': envelopes,
        'budgetLimits': budgetLimits,
        'debts': debts,
        'netWorth': netWorth,
        'templates': templates,
        'quickAdd': quickAdd,
        'receiptScan': receiptScan,
        'csvImport': csvImport,
        'qrImport': qrImport,
        'search': search,
        'tagFilter': tagFilter,
        'healthScore': healthScore,
        'reconciliation': reconciliation,
        'exchangeRate': exchangeRate,
        'goldPrice': goldPrice,
        'oilPrice': oilPrice,
        'currencyConverter': currencyConverter,
        'split': split,
      };

  factory FeatureFlags.fromMap(Map<String, bool> map) {
    const d = FeatureFlags();
    return FeatureFlags(
      recurring: map['recurring'] ?? d.recurring,
      accounts: map['accounts'] ?? d.accounts,
      envelopes: map['envelopes'] ?? d.envelopes,
      budgetLimits: map['budgetLimits'] ?? d.budgetLimits,
      debts: map['debts'] ?? d.debts,
      netWorth: map['netWorth'] ?? d.netWorth,
      templates: map['templates'] ?? d.templates,
      quickAdd: map['quickAdd'] ?? d.quickAdd,
      receiptScan: map['receiptScan'] ?? d.receiptScan,
      csvImport: map['csvImport'] ?? d.csvImport,
      qrImport: map['qrImport'] ?? (map['qrShare'] ?? d.qrImport),
      search: map['search'] ?? d.search,
      tagFilter: map['tagFilter'] ?? d.tagFilter,
      healthScore: map['healthScore'] ?? d.healthScore,
      reconciliation: map['reconciliation'] ?? d.reconciliation,
      exchangeRate: map['exchangeRate'] ?? d.exchangeRate,
      goldPrice: map['goldPrice'] ?? d.goldPrice,
      oilPrice: map['oilPrice'] ?? d.oilPrice,
      currencyConverter: map['currencyConverter'] ?? d.currencyConverter,
      split: map['split'] ?? d.split,
    );
  }
}

enum KeypadLayout { ordered, randomized }

class SecuritySettings {
  final bool pinEnabled;
  final String? pinHash; // base64 PBKDF2-SHA256
  final String? pinSalt;
  final int lockTimeoutMinutes; // 0 = never
  final KeypadLayout keypadLayout;
  final bool biometricEnabled;
  final int pinFailCount;
  final String? pinLockoutUntil; // ISO timestamp

  const SecuritySettings({
    this.pinEnabled = false,
    this.pinHash,
    this.pinSalt,
    this.lockTimeoutMinutes = 5,
    this.keypadLayout = KeypadLayout.ordered,
    this.biometricEnabled = false,
    this.pinFailCount = 0,
    this.pinLockoutUntil,
  });

  SecuritySettings copyWith({
    bool? pinEnabled,
    String? pinHash,
    String? pinSalt,
    int? lockTimeoutMinutes,
    KeypadLayout? keypadLayout,
    bool? biometricEnabled,
    int? pinFailCount,
    String? pinLockoutUntil,
    bool clearLockout = false,
  }) =>
      SecuritySettings(
        pinEnabled: pinEnabled ?? this.pinEnabled,
        pinHash: pinHash ?? this.pinHash,
        pinSalt: pinSalt ?? this.pinSalt,
        lockTimeoutMinutes: lockTimeoutMinutes ?? this.lockTimeoutMinutes,
        keypadLayout: keypadLayout ?? this.keypadLayout,
        biometricEnabled: biometricEnabled ?? this.biometricEnabled,
        pinFailCount: pinFailCount ?? this.pinFailCount,
        pinLockoutUntil:
            clearLockout ? null : (pinLockoutUntil ?? this.pinLockoutUntil),
      );
}

class TaxSettings {
  final bool enabled;
  final String country; // ISO-ish code: MM, SG, TH, US, GB, AU

  const TaxSettings({this.enabled = false, this.country = 'MM'});

  TaxSettings copyWith({bool? enabled, String? country}) => TaxSettings(
        enabled: enabled ?? this.enabled,
        country: country ?? this.country,
      );
}
