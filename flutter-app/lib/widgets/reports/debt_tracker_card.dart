import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/t.dart';
import '../../models/debt.dart';
import 'report_format.dart';

/// Debt-payoff progress summary — ported from DebtTracker.js.
class DebtTrackerCard extends ConsumerWidget {
  final List<Debt> debts;
  final VoidCallback? onManage;

  const DebtTrackerCard({super.key, required this.debts, this.onManage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (debts.isEmpty) return const SizedBox.shrink();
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
                  t(ref, 'debts.title'),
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
            for (final debt in debts) ...[
              _debtRow(context, debt),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }

  Widget _debtRow(BuildContext context, Debt debt) {
    final paid = debt.paidAmount.clamp(0, debt.principal);
    final remaining = (debt.principal - paid).clamp(0, double.infinity);
    final pct = debt.principal > 0 ? (paid / debt.principal * 100) : 0.0;
    final done = remaining <= 0;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                if (done) ...[
                  Icon(Icons.check_circle, size: 16, color: Colors.green.shade400),
                  const SizedBox(width: 4),
                ],
                Text(debt.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ],
            ),
            Text(
              '${fmtAmount(remaining)} left of ${fmtAmount(debt.principal)}',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: (pct.clamp(0, 100)) / 100,
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation(done ? Colors.green.shade400 : Colors.red.shade300),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${pct.toStringAsFixed(1)}% paid',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
            if (debt.interestRate != null)
              Text('${debt.interestRate}% interest',
                  style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
          ],
        ),
      ],
    );
  }
}
