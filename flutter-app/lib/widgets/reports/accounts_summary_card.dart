import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/t.dart';
import '../../models/account.dart';
import '../../models/transaction.dart';
import '../../utils/net_worth.dart';
import '../../utils/tag_colors.dart';
import 'report_format.dart';
import 'report_strings.dart';

/// Per-account running balances — ported from AccountsSummary.js.
class AccountsSummaryCard extends ConsumerWidget {
  final List<Account> accounts;
  final List<Txn> transactions;
  final bool showCleared;
  final VoidCallback? onManage;

  const AccountsSummaryCard({
    super.key,
    required this.accounts,
    required this.transactions,
    this.showCleared = false,
    this.onManage,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = accounts.where((a) => !a.archived).toList();
    if (active.isEmpty) return const SizedBox.shrink();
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
                  t(ref, 'settings.accounts'),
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
            const SizedBox(height: 12),
            for (final a in active)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                          color: colorForTagIndex(a.colorIndex), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(a.name, style: const TextStyle(fontSize: 13))),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Builder(builder: (context) {
                          final balance = accountBalanceOf(a.id, transactions);
                          return Text(
                            fmtAmount(balance),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: balance < 0 ? Colors.red : scheme.onSurface,
                            ),
                          );
                        }),
                        if (showCleared)
                          Builder(builder: (context) {
                            final cleared = accountBalanceOf(
                                a.id, transactions.where((t) => t.cleared).toList());
                            return Text(
                              '${rt(ref, 'accounts.cleared')}: ${fmtAmount(cleared)}',
                              style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
                            );
                          }),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
