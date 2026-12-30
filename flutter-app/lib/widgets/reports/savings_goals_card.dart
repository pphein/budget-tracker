import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/savings_goal.dart';
import '../../models/transaction.dart';
import '../../providers/savings_goals_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../screens/savings/savings_goals_screen.dart';

const Map<String, Map<String, String>> _kStrings = {
  'en': {'title': 'Savings Goals', 'manage': 'Manage', 'by': 'By'},
  'my': {'title': 'စုဆောင်းငွေ ပန်းတိုင်များ', 'manage': 'စီမံမည်', 'by': 'မှ'},
};

String _lt(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _kStrings[lang]?[key] ?? _kStrings['en']![key] ?? key;
}

/// Always-visible (not feature-flag-gated) inline progress summary for all
/// savings goals — ported from SavingsGoals.js. Renders nothing when there
/// are no goals yet; tapping "Manage" opens the full SavingsGoalsScreen.
class SavingsGoalsCard extends ConsumerWidget {
  const SavingsGoalsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(savingsGoalsProvider).valueOrNull ?? const <SavingsGoal>[];
    if (goals.isEmpty) return const SizedBox.shrink();
    final transactions = ref.watch(transactionsProvider).valueOrNull ?? const [];
    final fmt = NumberFormat.decimalPattern();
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
                Text(_lt(ref, 'title'),
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600, color: scheme.primary)),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SavingsGoalsScreen()),
                  ),
                  child: Text(_lt(ref, 'manage'), style: TextStyle(fontSize: 12, color: scheme.primary)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < goals.length; i++) ...[
              _goalRow(context, ref, goals[i], transactions, fmt),
              if (i != goals.length - 1) const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _goalRow(
      BuildContext context, WidgetRef ref, SavingsGoal goal, List<Txn> transactions, NumberFormat fmt) {
    final scheme = Theme.of(context).colorScheme;
    final current = computeSavingsGoalCurrent(goal, transactions);
    final clampedCurrent = current < 0 ? 0.0 : current;
    final pct = goal.targetAmount > 0
        ? (clampedCurrent / goal.targetAmount * 100).clamp(0, 100).toDouble()
        : 0.0;
    final done = pct >= 100;
    final deadline = goal.deadline == null ? null : DateTime.tryParse(goal.deadline!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  if (done) ...[
                    const Icon(Icons.emoji_events, size: 16, color: Colors.amber),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(goal.name,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
            Text('${fmt.format(clampedCurrent)} / ${fmt.format(goal.targetAmount)}',
                style: TextStyle(fontSize: 11, color: scheme.outline)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: pct / 100,
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
            color: done ? Colors.amber : scheme.primary,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${pct.toStringAsFixed(1)}%', style: TextStyle(fontSize: 11, color: scheme.outline)),
            if (deadline != null)
              Text('${_lt(ref, 'by')} ${DateFormat.yMMMd().format(deadline)}',
                  style: TextStyle(fontSize: 11, color: scheme.outline)),
          ],
        ),
      ],
    );
  }
}
