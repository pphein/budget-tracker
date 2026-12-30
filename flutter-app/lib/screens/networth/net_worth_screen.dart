import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../i18n/t.dart';
import '../../models/account.dart';
import '../../models/asset.dart';
import '../../models/debt.dart';
import '../../models/transaction.dart';
import '../../providers/accounts_provider.dart';
import '../../providers/assets_provider.dart';
import '../../providers/debts_provider.dart';
import '../../providers/repo_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../utils/net_worth.dart';
import '../../widgets/common/toast.dart';

/// Small local strings map for text not already present in
/// lib/i18n/strings.dart (owned by a different concurrently-edited batch).
const Map<String, Map<String, String>> _strings = {
  'en': {
    'typeBank': 'Bank',
    'typeGold': 'Gold',
    'typeOther': 'Other',
    'goldPriceHint': 'Set a Myanmar gold price in Settings to value this asset.',
    'added': 'Asset added',
    'kyatTha': 'kyat-tha',
    'nameRequired': 'Enter a name and a value',
  },
  'my': {
    'typeBank': 'ဘဏ်',
    'typeGold': 'ရွှေ',
    'typeOther': 'အခြား',
    'goldPriceHint': 'ဤပိုင်ဆိုင်မှုကို တန်ဖိုးဖြတ်ရန် ဆက်တင်တွင် မြန်မာ့ရွှေစျေးကို သတ်မှတ်ပါ။',
    'added': 'ပိုင်ဆိုင်မှု ထည့်ပြီးပါပြီ',
    'kyatTha': 'ကျပ်သား',
    'nameRequired': 'အမည်နှင့် တန်ဖိုး ထည့်ပါ',
  },
};

String _ls(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _strings[lang]?[key] ?? _strings['en']![key]!;
}

final _fmt = NumberFormat.decimalPattern();
String _money(double n) => _fmt.format(n.round());

/// Myanmar gold price (MMK per kyat-tha), used to value gold-denominated
/// assets. settingsRepositoryProvider already exists (lib/providers/repo_providers.dart);
/// this just reads one of its existing getters without a dedicated AsyncNotifier.
final _myanmarGoldPriceProvider = FutureProvider<double?>(
  (ref) => ref.read(settingsRepositoryProvider).getMyanmarGoldPrice(),
);

class NetWorthScreen extends ConsumerWidget {
  const NetWorthScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsAsync = ref.watch(accountsProvider);
    final transactionsAsync = ref.watch(transactionsProvider);
    final assetsAsync = ref.watch(assetsProvider);
    final debtsAsync = ref.watch(debtsProvider);
    final goldPriceAsync = ref.watch(_myanmarGoldPriceProvider);

    final loading = accountsAsync.isLoading ||
        transactionsAsync.isLoading ||
        assetsAsync.isLoading ||
        debtsAsync.isLoading;

    final error = accountsAsync.error ??
        transactionsAsync.error ??
        assetsAsync.error ??
        debtsAsync.error;

    return Scaffold(
      appBar: AppBar(title: Text(t(ref, 'networth.title'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Text('$error'))
              : _buildBody(
                  context,
                  ref,
                  accounts: accountsAsync.value ?? const [],
                  transactions: transactionsAsync.value ?? const [],
                  assets: assetsAsync.value ?? const [],
                  debts: debtsAsync.value ?? const [],
                  goldPrice: goldPriceAsync.value,
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddAssetSheet(context, ref, goldPriceAsync.value),
        icon: const Icon(Icons.add),
        label: Text(t(ref, 'networth.addAsset')),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref, {
    required List<Account> accounts,
    required List<Txn> transactions,
    required List<Asset> assets,
    required List<Debt> debts,
    required double? goldPrice,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final result = calcNetWorth(
      accounts: accounts,
      transactions: transactions,
      assets: assets,
      debts: debts,
      goldPriceMyanmarPerUnit: goldPrice ?? 0,
    );

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_money(result.netWorth)} MMK',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: result.netWorth < 0 ? scheme.error : null,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                _summaryRow(context, t(ref, 'networth.accountBalances'), result.accountBalance),
                _summaryRow(context, t(ref, 'networth.otherAssets'), result.assetsValue),
                _summaryRow(
                  context,
                  t(ref, 'networth.debtsRemaining'),
                  -result.debtsRemaining,
                  isNegative: true,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            t(ref, 'networth.otherAssets'),
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        const SizedBox(height: 8),
        if (assets.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                t(ref, 'networth.none'),
                style: TextStyle(color: scheme.outline),
              ),
            ),
          )
        else
          ...assets.map((a) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _AssetTile(asset: a, goldPrice: goldPrice),
              )),
      ],
    );
  }

  Widget _summaryRow(BuildContext context, String label, double value, {bool isNegative = false}) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: scheme.outline)),
          Text(
            '${isNegative && value < 0 ? '-' : ''}${_money(value.abs())}',
            style: TextStyle(color: isNegative ? scheme.error : null),
          ),
        ],
      ),
    );
  }

  void _openAddAssetSheet(BuildContext context, WidgetRef ref, double? goldPrice) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AddAssetSheet(goldPrice: goldPrice),
    );
  }
}

class _AssetTile extends ConsumerWidget {
  final Asset asset;
  final double? goldPrice;
  const _AssetTile({required this.asset, required this.goldPrice});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final value = asset.valueOf(goldPrice ?? 0);
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        title: Text(asset.name),
        subtitle: Text(
          asset.type == AssetType.gold
              ? '${_money(value)} MMK (${asset.goldUnits ?? 0} ${_ls(ref, 'kyatTha')})'
              : '${_money(value)} MMK',
        ),
        trailing: IconButton(
          icon: Icon(Icons.delete_outline, color: scheme.error),
          onPressed: () => _delete(context, ref),
        ),
      ),
    );
  }

  // Web deletes immediately on tap, no confirm/toast (App.js's handleDeleteAsset).
  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    await ref.read(assetsProvider.notifier).delete(asset.id!);
  }
}

class _AddAssetSheet extends ConsumerStatefulWidget {
  final double? goldPrice;
  const _AddAssetSheet({required this.goldPrice});

  @override
  ConsumerState<_AddAssetSheet> createState() => _AddAssetSheetState();
}

class _AddAssetSheetState extends ConsumerState<_AddAssetSheet> {
  final _nameController = TextEditingController();
  final _valueController = TextEditingController();
  AssetType _type = AssetType.bank;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _valueController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final value = double.tryParse(_valueController.text.trim());
    if (name.isEmpty || value == null || value <= 0) {
      showToast(context, _ls(ref, 'nameRequired'), isError: true);
      return;
    }
    setState(() => _saving = true);
    final asset = _type == AssetType.gold
        ? Asset(name: name, type: _type, goldUnits: value)
        : Asset(name: name, type: _type, value: value);
    await ref.read(assetsProvider.notifier).add(asset);
    if (!mounted) return;
    showToast(context, _ls(ref, 'added'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isGold = _type == AssetType.gold;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t(ref, 'networth.newAsset'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _nameController,
            decoration: InputDecoration(labelText: t(ref, 'networth.namePlaceholder')),
          ),
          const SizedBox(height: 8),
          SegmentedButton<AssetType>(
            segments: [
              ButtonSegment(value: AssetType.bank, label: Text(_ls(ref, 'typeBank'))),
              ButtonSegment(value: AssetType.gold, label: Text(_ls(ref, 'typeGold'))),
              ButtonSegment(value: AssetType.other, label: Text(_ls(ref, 'typeOther'))),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _valueController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: isGold
                  ? t(ref, 'networth.weightPlaceholder')
                  : t(ref, 'networth.valuePlaceholder'),
            ),
          ),
          if (isGold && (widget.goldPrice == null || widget.goldPrice == 0)) ...[
            const SizedBox(height: 6),
            Text(
              _ls(ref, 'goldPriceHint'),
              style: TextStyle(color: Theme.of(context).colorScheme.tertiary, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: const Icon(Icons.add),
              label: Text(t(ref, 'networth.addAsset')),
            ),
          ),
        ],
      ),
    );
  }
}
