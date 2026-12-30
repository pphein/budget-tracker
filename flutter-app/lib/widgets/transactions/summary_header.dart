import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../i18n/t.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';

final _fmt = NumberFormat.decimalPattern();

/// Income / Expense / Net stat row shown above the add-transaction form on
/// both tabs — equivalent to the original app's SummaryCards.js (tab
/// switching itself is handled by the bottom NavigationBar in HomeShell, so
/// this is display-only here).
class SummaryHeader extends ConsumerWidget {
  final List<Txn> periodTransactions;
  const SummaryHeader({super.key, required this.periodTransactions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final income = periodTransactions
        .where((t) => t.type == TransactionType.income)
        .fold<double>(0, (s, t) => s + t.amount);
    final expense = periodTransactions
        .where((t) => t.type == TransactionType.expense)
        .fold<double>(0, (s, t) => s + t.amount);
    final net = income - expense;

    Widget stat(String label, double value, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(label, style: theme.textTheme.labelSmall?.copyWith(color: color)),
                const SizedBox(height: 2),
                Text(
                  _fmt.format(value),
                  style: theme.textTheme.titleSmall?.copyWith(color: color, fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Row(
        children: [
          stat(t(ref, 'tab.income'), income, Colors.green),
          const SizedBox(width: 8),
          stat(t(ref, 'tab.expense'), expense, Colors.red),
          const SizedBox(width: 8),
          stat(t(ref, 'tab.net'), net, net >= 0 ? theme.colorScheme.primary : Colors.red),
        ],
      ),
    );
  }
}
