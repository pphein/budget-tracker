import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/t.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/filter_provider.dart';
import 'report_format.dart';

/// Income / Expense / Net totals for the currently filtered period —
/// ported from SummaryCards.js. Tapping a card switches the active tab,
/// same as the original (SummaryCards doubles as the tab switcher there).
class SummaryCards extends ConsumerWidget {
  final List<Txn> periodTransactions;
  const SummaryCards({super.key, required this.periodTransactions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final income = periodTransactions
        .where((t) => t.type == TransactionType.income)
        .fold<double>(0, (s, t) => s + t.amount);
    final expense = periodTransactions
        .where((t) => t.type == TransactionType.expense)
        .fold<double>(0, (s, t) => s + t.amount);
    final net = income - expense;
    final activeTab = ref.watch(selectedTabProvider);
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Expanded(
          child: _SummaryCard(
            label: t(ref, 'tab.income'),
            value: fmtAmount(income),
            color: Colors.green,
            selected: activeTab == AppTab.income,
            onTap: () => ref.read(selectedTabProvider.notifier).state = AppTab.income,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryCard(
            label: t(ref, 'tab.expense'),
            value: fmtAmount(expense),
            color: Colors.red,
            selected: activeTab == AppTab.expense,
            onTap: () => ref.read(selectedTabProvider.notifier).state = AppTab.expense,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryCard(
            label: t(ref, 'tab.net'),
            value: (net < 0 ? '-' : '') + fmtAmount(net.abs()),
            color: net >= 0 ? scheme.primary : Colors.red,
            selected: activeTab == AppTab.balance,
            onTap: () => ref.read(selectedTabProvider.notifier).state = AppTab.balance,
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _SummaryCard({
    required this.label,
    required this.value,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: selected ? Border.all(color: color, width: 2) : null,
          ),
          child: Column(
            children: [
              Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: color, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
