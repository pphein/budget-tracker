import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/t.dart';
import '../../models/account.dart';
import '../../models/asset.dart';
import '../../models/debt.dart';
import '../../models/transaction.dart';
import '../../providers/repo_providers.dart';
import '../../utils/net_worth.dart';
import 'report_format.dart';

/// Reads the Myanmar gold price (kyat-tha) the settings screen stores —
/// not exposed via settings_provider.dart yet, so this reads the existing
/// repository directly. Purely additive, no schema/repo change.
final _myanmarGoldPriceProvider =
    FutureProvider((ref) => ref.read(settingsRepositoryProvider).getMyanmarGoldPrice());

/// Net worth summary (accounts + other assets - remaining debt) — ported
/// from NetWorthCard.js.
class NetWorthCard extends ConsumerWidget {
  final List<Account> accounts;
  final List<Txn> transactions;
  final List<Asset> assets;
  final List<Debt> debts;
  final VoidCallback? onManage;

  const NetWorthCard({
    super.key,
    required this.accounts,
    required this.transactions,
    required this.assets,
    required this.debts,
    this.onManage,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goldPrice = ref.watch(_myanmarGoldPriceProvider).valueOrNull ?? 0;
    final result = calcNetWorth(
      accounts: accounts,
      transactions: transactions,
      assets: assets,
      debts: debts,
      goldPriceMyanmarPerUnit: goldPrice,
    );
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  t(ref, 'networth.title'),
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, color: scheme.primary),
                ),
                if (onManage != null)
                  TextButton(
                    onPressed: onManage,
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(t(ref, 'common.manage'),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              fmtAmount(result.netWorth),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: result.netWorth < 0 ? Colors.red : scheme.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            _row(context, t(ref, 'networth.accountBalances'), fmtAmount(result.accountBalance)),
            _row(context, t(ref, 'networth.otherAssets'), fmtAmount(result.assetsValue)),
            _row(context, t(ref, 'networth.debtsRemaining'), '-${fmtAmount(result.debtsRemaining)}',
                valueColor: Colors.red),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value, {Color? valueColor}) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
          Text(value,
              style: TextStyle(fontSize: 13, color: valueColor ?? scheme.onSurface)),
        ],
      ),
    );
  }
}
