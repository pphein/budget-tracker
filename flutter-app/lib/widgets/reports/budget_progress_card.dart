import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'report_format.dart';
import 'report_strings.dart';

/// Per-tag budget-limit progress bars — ported from BudgetProgress.js.
class BudgetProgressCard extends ConsumerWidget {
  final Map<String, double> expenseByTag;
  final Map<String, double> limits;

  const BudgetProgressCard({super.key, required this.expenseByTag, required this.limits});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = limits.entries.where((e) => e.value > 0).toList();
    if (entries.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rt(ref, 'budget.title'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            for (final e in entries) ...[
              _budgetRow(context, ref, e.key, expenseByTag[e.key] ?? 0, e.value),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }

  Widget _budgetRow(BuildContext context, WidgetRef ref, String tag, double spent, double limit) {
    final pct = (spent / limit * 100).clamp(0, 100).toDouble();
    final over = spent > limit;
    final warn = !over && pct >= 80;
    final color = over ? Colors.red : (warn ? Colors.orange : Colors.green);
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(tag, style: const TextStyle(fontSize: 13)),
            Text(
              '${fmtAmount(spent)} / ${fmtAmount(limit)}${over ? ' ${rt(ref, 'budget.over')}' : ''}',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: pct / 100,
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}
