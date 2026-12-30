import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_settings.dart';
import '../../providers/repo_providers.dart';
import '../../providers/settings_provider.dart';
import '../../utils/gold_price.dart';
import '../../utils/tax_calculator.dart';

// ─────────────────────────────────────────────────────────────────────────
// Local i18n — this section's strings aren't in lib/i18n/strings.dart (that
// file is owned by another concurrent batch), so a tiny local table + lookup
// mirrors its shape instead.
// ─────────────────────────────────────────────────────────────────────────
const Map<String, Map<String, String>> _strings = {
  'en': {
    'goldPrice': 'Gold Price',
    'worldGold': 'World Gold (USD / oz)',
    'worldGoldHint': 'e.g. 2350',
    'fetchLive': 'Live',
    'fetching': 'Fetching…',
    'apiKeyLabel': 'goldapi.io API Key',
    'apiKeyHint': 'goldapi-xxxxxxxxxxxx-io',
    'fetchErrorNoKey': 'Enter a goldapi.io API key first',
    'fetchErrorFailed': 'Could not fetch live price — check the API key',
    'myanmarGold': 'Myanmar Gold (MMK / ကျပ်)',
    'myanmarGoldManual': 'manual',
    'myanmarGoldHint': 'e.g. 560000',
    'save': 'Save',
    'saved': 'Saved!',
    'goldChart': 'Gold Price Chart',
    'goldChartHint': 'Monthly trend chart (requires goldapi.io key)',
    'exchangeRate': 'Exchange Rate',
    'exchangeRateHint':
        'Shows live USD rates (SGD, THB, EUR, JPY…) on the home screen. Refreshes every hour.',
    'exchangeChart': 'Dollar Rate Chart',
    'exchangeChartHint': 'Monthly USD rate trend (SGD, THB, EUR…)',
    'oilChart': 'Oil Price Chart',
    'oilChartHint': 'WTI & Brent monthly trend — no API key needed',
    'currencyConverter': 'Currency Converter',
    'currencyConverterHint': 'Quick converter using live exchange rates',
    'taxCalculator': 'Income Tax Calculator',
    'taxCalculatorHint': 'Shows monthly tax estimate on home screen',
    'taxCountry': 'Tax Country',
  },
  'my': {
    'goldPrice': 'ရွှေဈေးနှုန်း',
    'worldGold': 'ကမ္ဘာ့ရွှေဈေး (USD / oz)',
    'worldGoldHint': 'ဥပမာ 2350',
    'fetchLive': 'တိုက်ရိုက်',
    'fetching': 'ယူနေသည်…',
    'apiKeyLabel': 'goldapi.io API Key',
    'apiKeyHint': 'goldapi-xxxxxxxxxxxx-io',
    'fetchErrorNoKey': 'goldapi.io API key အရင်ထည့်ပါ',
    'fetchErrorFailed': 'တိုက်ရိုက်ဈေးနှုန်း မယူနိုင်ပါ — API key စစ်ပါ',
    'myanmarGold': 'မြန်မာရွှေဈေး (MMK / ကျပ်)',
    'myanmarGoldManual': 'လက်ဖြင့်ထည့်ရန်',
    'myanmarGoldHint': 'ဥပမာ 560000',
    'save': 'သိမ်းမည်',
    'saved': 'သိမ်းပြီး!',
    'goldChart': 'ရွှေဈေးနှုန်း ဂရပ်',
    'goldChartHint': 'လစဉ်လမ်းကြောင်းဂရပ် (goldapi.io key လိုအပ်သည်)',
    'exchangeRate': 'ငွေလဲနှုန်း',
    'exchangeRateHint':
        'ပင်မစာမျက်နှာတွင် USD နှုန်း (SGD, THB, EUR, JPY…) ပြသည်။ တစ်နာရီတစ်ခါ အသစ်ပြန်ယူသည်။',
    'exchangeChart': 'ဒေါ်လာနှုန်း ဂရပ်',
    'exchangeChartHint': 'လစဉ် USD နှုန်းလမ်းကြောင်း (SGD, THB, EUR…)',
    'oilChart': 'ရေနံဈေးနှုန်း ဂရပ်',
    'oilChartHint': 'WTI & Brent လစဉ်လမ်းကြောင်း — API key မလိုပါ',
    'currencyConverter': 'ငွေလဲကိရိယာ',
    'currencyConverterHint': 'တိုက်ရိုက်ငွေလဲနှုန်းဖြင့် လျင်မြန်စွာ ပြောင်းခြင်း',
    'taxCalculator': 'ဝင်ငွေခွန် တွက်စက်',
    'taxCalculatorHint': 'ပင်မစာမျက်နှာတွင် လစဉ်ခွန်ခန့်မှန်းချက် ပြသည်',
    'taxCountry': 'အခွန်နိုင်ငံ',
  },
};

String _lt(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _strings[lang]?[key] ?? _strings['en']![key] ?? key;
}

/// Settings-screen configuration panel for the gold price, exchange-rate bar
/// and tax calculator home-screen widgets. No required args — meant to be
/// dropped into a longer settings screen (no Scaffold/AppBar of its own).
class MarketDataSettingsSection extends ConsumerStatefulWidget {
  const MarketDataSettingsSection({super.key});

  @override
  ConsumerState<MarketDataSettingsSection> createState() =>
      _MarketDataSettingsSectionState();
}

class _MarketDataSettingsSectionState
    extends ConsumerState<MarketDataSettingsSection> {
  final _worldCtrl = TextEditingController();
  final _myanmarCtrl = TextEditingController();
  final _apiKeyCtrl = TextEditingController();
  bool _showApiKey = false;
  bool _fetching = false;
  bool _saved = false;
  String? _fetchError;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _worldCtrl.dispose();
    _myanmarCtrl.dispose();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final repo = ref.read(settingsRepositoryProvider);
    final world = await repo.getWorldGoldPrice();
    final myanmar = await repo.getMyanmarGoldPrice();
    final apiKey = await ref.read(goldApiKeyProvider.future);
    if (!mounted) return;
    setState(() {
      if (world != null) _worldCtrl.text = _trimNum(world);
      if (myanmar != null) _myanmarCtrl.text = _trimNum(myanmar);
      if (apiKey != null && apiKey.isNotEmpty) _apiKeyCtrl.text = apiKey;
    });
  }

  String _trimNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  Future<void> _handleFetchLive() async {
    final key = _apiKeyCtrl.text.trim();
    if (key.isEmpty) {
      setState(() => _fetchError = _lt(ref, 'fetchErrorNoKey'));
      return;
    }
    setState(() {
      _fetching = true;
      _fetchError = null;
    });
    final result = await fetchWorldGoldPrice(key);
    if (!mounted) return;
    setState(() {
      _fetching = false;
      if (result != null) {
        _worldCtrl.text = _trimNum(result.worldPricePerOz);
      } else {
        _fetchError = _lt(ref, 'fetchErrorFailed');
      }
    });
  }

  Future<void> _handleSaveGold() async {
    final repo = ref.read(settingsRepositoryProvider);
    final apiKey = _apiKeyCtrl.text.trim();
    if (apiKey.isNotEmpty) {
      await ref.read(goldApiKeyProvider.notifier).set(apiKey);
    }
    final world = double.tryParse(_worldCtrl.text.trim());
    if (world != null) await repo.setWorldGoldPrice(world);
    final myanmar = double.tryParse(_myanmarCtrl.text.trim());
    if (myanmar != null) await repo.setMyanmarGoldPrice(myanmar);
    if (!mounted) return;
    setState(() => _saved = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _saved = false);
    });
  }

  Future<void> _setShowGoldBar(bool value) async {
    await ref.read(settingsRepositoryProvider).setShowGoldBar(value);
    ref.invalidate(showGoldBarProvider);
  }

  Future<void> _setShowExchangeBar(bool value) async {
    await ref.read(settingsRepositoryProvider).setShowExchangeBar(value);
    ref.invalidate(showExchangeBarProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showGoldBar = ref.watch(showGoldBarProvider).valueOrNull ?? true;
    final showExchangeBar =
        ref.watch(showExchangeBarProvider).valueOrNull ?? true;
    final flags = ref.watch(featureFlagsProvider).valueOrNull ?? const FeatureFlags();
    final taxSettings = ref.watch(taxSettingsProvider).valueOrNull ?? const TaxSettings();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(context, _lt(ref, 'goldPrice'),
            trailing: Switch(value: showGoldBar, onChanged: _setShowGoldBar)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_lt(ref, 'worldGold'), style: theme.textTheme.labelSmall),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _worldCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: _lt(ref, 'worldGoldHint'),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() => _fetchError = null),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _fetching ? null : _handleFetchLive,
                    icon: _fetching
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh, size: 16),
                    label: Text(
                      _fetching ? _lt(ref, 'fetching') : _lt(ref, 'fetchLive'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(_lt(ref, 'apiKeyLabel'), style: theme.textTheme.labelSmall),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _apiKeyCtrl,
                      obscureText: !_showApiKey,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: _lt(ref, 'apiKeyHint'),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() => _fetchError = null),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _showApiKey = !_showApiKey),
                    icon: Icon(_showApiKey ? Icons.visibility_off : Icons.visibility),
                  ),
                ],
              ),
              if (_fetchError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(_fetchError!,
                      style: TextStyle(color: theme.colorScheme.error, fontSize: 12)),
                ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(_lt(ref, 'myanmarGold'),
                                style: theme.textTheme.labelSmall),
                            const SizedBox(width: 6),
                            Text(_lt(ref, 'myanmarGoldManual'),
                                style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.outline)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _myanmarCtrl,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: _lt(ref, 'myanmarGoldHint'),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  style: _saved
                      ? FilledButton.styleFrom(backgroundColor: Colors.green)
                      : null,
                  onPressed: _handleSaveGold,
                  child: Text(_saved ? _lt(ref, 'saved') : _lt(ref, 'save')),
                ),
              ),
            ],
          ),
        ),
        SwitchListTile(
          title: Text(_lt(ref, 'goldChart')),
          subtitle: Text(_lt(ref, 'goldChartHint')),
          value: flags.goldPrice,
          onChanged: (v) => ref.read(featureFlagsProvider.notifier).set('goldPrice', v),
        ),
        const Divider(height: 1),

        _sectionHeader(context, _lt(ref, 'exchangeRate'),
            trailing: Switch(value: showExchangeBar, onChanged: _setShowExchangeBar)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(_lt(ref, 'exchangeRateHint'),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline)),
        ),
        SwitchListTile(
          title: Text(_lt(ref, 'exchangeChart')),
          subtitle: Text(_lt(ref, 'exchangeChartHint')),
          value: flags.exchangeRate,
          onChanged: (v) =>
              ref.read(featureFlagsProvider.notifier).set('exchangeRate', v),
        ),
        const Divider(height: 1),

        SwitchListTile(
          title: Text(_lt(ref, 'oilChart')),
          subtitle: Text(_lt(ref, 'oilChartHint')),
          value: flags.oilPrice,
          onChanged: (v) => ref.read(featureFlagsProvider.notifier).set('oilPrice', v),
        ),
        SwitchListTile(
          title: Text(_lt(ref, 'currencyConverter')),
          subtitle: Text(_lt(ref, 'currencyConverterHint')),
          value: flags.currencyConverter,
          onChanged: (v) =>
              ref.read(featureFlagsProvider.notifier).set('currencyConverter', v),
        ),
        const Divider(height: 1),

        SwitchListTile(
          title: Text(_lt(ref, 'taxCalculator')),
          subtitle: Text(_lt(ref, 'taxCalculatorHint')),
          value: taxSettings.enabled,
          onChanged: (v) => ref
              .read(taxSettingsProvider.notifier)
              .set(taxSettings.copyWith(enabled: v)),
        ),
        if (taxSettings.enabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_lt(ref, 'taxCountry'), style: theme.textTheme.labelSmall),
                const SizedBox(height: 8),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.2,
                  children: taxCountries.map((c) {
                    final active = taxSettings.country == c.code;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => ref
                          .read(taxSettingsProvider.notifier)
                          .set(taxSettings.copyWith(country: c.code)),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active
                                ? theme.colorScheme.primary
                                : Colors.transparent,
                            width: 2,
                          ),
                          color: active
                              ? theme.colorScheme.primaryContainer
                              : theme.colorScheme.surfaceContainerHighest,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(c.flag, style: const TextStyle(fontSize: 18)),
                            Text(
                              c.name,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: active
                                    ? theme.colorScheme.onPrimaryContainer
                                    : theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _sectionHeader(BuildContext context, String title, {Widget? trailing}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
