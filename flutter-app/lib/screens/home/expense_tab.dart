import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/budget_provider.dart';
import '../../providers/filter_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../utils/envelopes.dart';
import '../../widgets/common/month_year_filter.dart';
import '../../widgets/reports/budget_progress_card.dart';
import '../../widgets/reports/envelope_progress_card.dart';
import '../../widgets/reports/market_data_header.dart';
import '../../widgets/reports/report_format.dart';
import '../../widgets/transactions/add_transaction_form.dart';
import '../../widgets/transactions/record_list.dart';
import '../../widgets/transactions/summary_header.dart';

/// Expense tab: add-expense form + filterable, date-sorted record list —
/// equivalent to the expense half of the original App.js.
class ExpenseTab extends ConsumerWidget {
  const ExpenseTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txnsAsync = ref.watch(transactionsProvider);
    final years = ref.watch(filterYearsProvider);
    final months = ref.watch(filterMonthsProvider);
    final flags = ref.watch(featureFlagsProvider).valueOrNull;
    final budgetLimits = ref.watch(budgetLimitsProvider).valueOrNull ?? const {};

    final allTransactions = txnsAsync.valueOrNull ?? const [];
    final periodTransactions = allTransactions.where((t) {
      if (t.isDeleted) return false;
      final d = t.dateTime;
      if (years.isNotEmpty && !years.contains(d.year)) return false;
      if (months.isNotEmpty && !months.contains(d.month)) return false;
      return true;
    }).toList();

    // Envelope mode takes precedence over plain budget limits when both are
    // enabled (matches web's App.js:1308-1327 `if`/`else if`).
    final showEnvelopes = flags?.envelopes ?? false;
    final showBudgetLimits = !showEnvelopes && (flags?.budgetLimits ?? false);

    return ListView(
      children: [
        const MonthYearFilterBar(),
        const MarketDataHeader(),
        SummaryHeader(periodTransactions: periodTransactions),
        const AddTransactionForm(type: TransactionType.expense),
        if (showEnvelopes) _EnvelopeSection(allTransactions: allTransactions),
        if (showBudgetLimits) ...[
          Builder(builder: (context) {
            final expenseByTag = <String, double>{};
            for (final t in periodTransactions) {
              if (t.type == TransactionType.expense) {
                expenseByTag[t.tag] = (expenseByTag[t.tag] ?? 0) + t.amount;
              }
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: BudgetProgressCard(expenseByTag: expenseByTag, limits: budgetLimits),
            );
          }),
        ],
        const TransactionRecordList(type: TransactionType.expense),
      ],
    );
  }
}

// Envelope progress is keyed to the real current month, not the active
// year/month filter — matches web, which always passes
// `monthKeyOf(new Date().toISOString())` to EnvelopeProgress regardless of
// `filterYears`/`filterMonths` (App.js:1310-1316).
class _EnvelopeSection extends ConsumerWidget {
  final List<Txn> allTransactions;
  const _EnvelopeSection({required this.allTransactions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthKey = monthKeyOf(DateTime.now());
    final allocationsAsync = ref.watch(envelopeAllocationsUpToProvider(monthKey));
    final allocationsByMonth = allocationsAsync.valueOrNull ?? const {};
    final balances = computeEnvelopeBalances(
      monthKey: monthKey,
      transactions: allTransactions,
      allocationsByMonth: allocationsByMonth,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: EnvelopeProgressCard(balances: balances),
    );
  }
}
