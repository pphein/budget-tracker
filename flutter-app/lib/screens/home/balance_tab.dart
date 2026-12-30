import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/t.dart';
import '../../models/transaction_type.dart';
import '../../providers/accounts_provider.dart';
import '../../providers/assets_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/debts_provider.dart';
import '../../providers/filter_provider.dart';
import '../../providers/recurring_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/savings_goals_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/templates_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../widgets/common/month_year_filter.dart';
import '../../widgets/common/skeleton_rows.dart';
import '../../widgets/reports/accounts_summary_card.dart';
import '../../widgets/reports/balance_trend_chart.dart';
import '../../widgets/reports/budget_forecast_card.dart';
import '../../widgets/reports/cash_flow_calendar_card.dart';
import '../../widgets/reports/debt_tracker_card.dart';
import '../../widgets/reports/insight_cards.dart';
import '../../widgets/reports/market_data_header.dart';
import '../../widgets/reports/net_worth_card.dart';
import '../../widgets/reports/report_i18n.dart';
import '../../widgets/reports/savings_goals_card.dart';
import '../../widgets/reports/spending_pie_chart.dart';
import '../../widgets/reports/summary_cards.dart';
import '../../widgets/reports/tag_charts_card.dart';
import '../../widgets/transactions/record_list.dart';
import '../../utils/csv_export.dart';
import '../accounts/accounts_screen.dart';
import '../accounts/transfer_dialog.dart';
import '../debts/debts_screen.dart';
import '../networth/net_worth_screen.dart';
import '../reminders/reminders_screen.dart';
import '../reports/monthly_report_screen.dart';

/// The primary Balance tab dashboard. Card order and gating are ported
/// directly from the `activeTab === 'balance'` slice of App.js (lines
/// ~1377-1527): HealthScore → SpendingInsights → Habits → AccountsSummary →
/// Transfer section → SavingsGoals → DebtTracker → NetWorth → TagTrend →
/// [SavingsRate, BudgetForecast] row → MonthComparison → TopSpendingTags →
/// RecurringVsOneOff → IncomeStability → CashFlowCalendar → TagHeatmap →
/// the "Balance" panel (Reminders/Report buttons → view toggle → chart →
/// pie chart → table). Market-data bars/charts are NOT part of this
/// sequence on web — they render once, shared above `SummaryCards` on every
/// tab (see market_data_cards.dart usage in income/expense/balance tabs).
class BalanceTab extends ConsumerWidget {
  const BalanceTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsProvider);

    return transactionsAsync.when(
      loading: () => const Padding(padding: EdgeInsets.all(16), child: SkeletonRows()),
      error: (e, _) => Center(child: Text('$e')),
      data: (transactions) {
        final filterYears = ref.watch(filterYearsProvider);
        final filterMonths = ref.watch(filterMonthsProvider);
        final balanceView = ref.watch(balanceViewProvider);
        final flags = ref.watch(featureFlagsProvider).valueOrNull;
        final accounts = ref.watch(accountsProvider).valueOrNull ?? const [];
        final tags = ref.watch(tagsProvider).valueOrNull ?? const [];
        final assets = ref.watch(assetsProvider).valueOrNull ?? const [];
        final debts = ref.watch(debtsProvider).valueOrNull ?? const [];
        final budgetLimits = ref.watch(budgetLimitsProvider).valueOrNull ?? const {};
        final savingsGoals = ref.watch(savingsGoalsProvider).valueOrNull ?? const [];
        final recurringRules = ref.watch(recurringProvider).valueOrNull ?? const [];
        final templates = ref.watch(templatesProvider).valueOrNull ?? const [];
        final overdueCount = ref.watch(overdueRemindersProvider).length;

        final liveTransactions = transactions.where((t) => !t.isDeleted).toList();
        final recurringTags =
            recurringRules.where((r) => r.active).map((r) => r.tag).toSet();
        final transferTemplates =
            templates.where((tpl) => tpl.type == TransactionType.transfer).toList();

        final periodTransactions = transactions.where((t) {
          final d = t.dateTime;
          if (filterYears.isNotEmpty && !filterYears.contains(d.year)) return false;
          if (filterMonths.isNotEmpty && !filterMonths.contains(d.month)) return false;
          return true;
        }).toList();

        final balanceData = buildBalanceData(periodTransactions, balanceView);

        final now = DateTime.now();
        final forecast = (flags?.budgetLimits ?? false)
            ? computeBudgetForecast(
                transactions: transactions,
                filterYears: filterYears,
                filterMonths: filterMonths,
                budgetLimits: budgetLimits,
                now: now,
              )
            : null;

        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
          children: [
            const MonthYearFilterBar(),
            const MarketDataHeader(),
            SummaryCards(periodTransactions: periodTransactions),
            const SizedBox(height: 12),

            if (flags?.healthScore ?? false) ...[
              HealthScoreCardW(
                transactions: liveTransactions,
                filterYears: filterYears,
                filterMonths: filterMonths,
                budgetLimits: budgetLimits,
              ),
              const SizedBox(height: 12),
            ],
            SpendingInsightsCard(transactions: liveTransactions),
            const SizedBox(height: 12),
            HabitsCardW(transactions: liveTransactions),
            const SizedBox(height: 12),

            if (flags?.accounts ?? false) ...[
              AccountsSummaryCard(
                accounts: accounts,
                transactions: transactions,
                showCleared: flags?.reconciliation ?? false,
                onManage: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AccountsScreen()),
                ),
              ),
              const SizedBox(height: 12),
              _TransferSection(templates: transferTemplates, showTemplates: flags?.templates ?? false),
              const SizedBox(height: 12),
            ],

            if (savingsGoals.isNotEmpty) ...[
              const SavingsGoalsCard(),
              const SizedBox(height: 12),
            ],
            if (flags?.debts ?? false) ...[
              DebtTrackerCard(
                debts: debts,
                onManage: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DebtsScreen()),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (flags?.netWorth ?? false) ...[
              NetWorthCard(
                accounts: accounts,
                transactions: transactions,
                assets: assets,
                debts: debts,
                onManage: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const NetWorthScreen()),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TagTrendChartCard(transactions: liveTransactions, tags: tags),
            const SizedBox(height: 12),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SavingsRateCardW(
                    transactions: liveTransactions,
                    filterYears: filterYears,
                    filterMonths: filterMonths,
                  ),
                ),
                if (forecast != null) ...[
                  const SizedBox(width: 12),
                  Expanded(child: BudgetForecastCard(data: forecast)),
                ],
              ],
            ),
            const SizedBox(height: 12),

            MonthComparisonCard(
              transactions: liveTransactions,
              filterYears: filterYears,
              filterMonths: filterMonths,
            ),
            const SizedBox(height: 12),
            TopSpendingTagsCardW(
              transactions: liveTransactions,
              tags: tags,
              filterYears: filterYears,
              filterMonths: filterMonths,
            ),
            const SizedBox(height: 12),
            if (flags?.recurring ?? false) ...[
              RecurringVsOneOffCardW(
                transactions: liveTransactions,
                filterYears: filterYears,
                filterMonths: filterMonths,
                recurringTags: recurringTags,
              ),
              const SizedBox(height: 12),
            ],
            IncomeStabilityCardW(transactions: liveTransactions),
            const SizedBox(height: 12),
            CashFlowCalendarCard(
              transactions: liveTransactions,
              filterYears: filterYears,
              filterMonths: filterMonths,
            ),
            const SizedBox(height: 12),
            TagExpenseHeatmapCard(transactions: liveTransactions, filterYears: filterYears),
            const SizedBox(height: 12),

            // ── "Balance" panel: Reminders/Report buttons, view toggle,
            // trend chart, spending pie chart, table (App.js:1474-1527+).
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(rt(ref, 'insights'),
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.bold)),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const RemindersScreen()),
                              ),
                              icon: overdueCount > 0
                                  ? Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                          color: Colors.red, shape: BoxShape.circle),
                                    )
                                  : const Icon(Icons.notifications_outlined, size: 16),
                              label: Text(rt(ref, 'reminders')),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const MonthlyReportScreen()),
                              ),
                              icon: const Icon(Icons.description_outlined, size: 18),
                              label: Text(rt(ref, 'monthlyReport')),
                            ),
                            if (balanceData.isNotEmpty)
                              FilledButton.icon(
                                style: FilledButton.styleFrom(backgroundColor: Colors.green),
                                onPressed: () => _exportBalanceCsv(balanceData, filterYears, filterMonths),
                                icon: const Icon(Icons.file_download_outlined, size: 16),
                                label: Text(rt(ref, 'export')),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    BalanceTrendChart(data: balanceData),
                    if (periodTransactions.any((t) => t.type == TransactionType.expense)) ...[
                      const SizedBox(height: 12),
                      SpendingPieChart(periodTransactions: periodTransactions, allTags: tags),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// Inline transfer entry point + history — matches web's App.js:1394-1435:
// a header with "+Transfer", an optional row of transfer-template quick
// picks, and a plain transfer-type record list (no search/filter bar).
class _TransferSection extends StatelessWidget {
  final List templates;
  final bool showTemplates;
  const _TransferSection({required this.templates, required this.showTemplates});

  @override
  Widget build(BuildContext context) {
    return Consumer(builder: (context, ref, _) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    t(ref, 'transfer.button'),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                    onPressed: () => showTransferDialog(context),
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(t(ref, 'transfer.button'), style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              if (showTemplates && templates.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 56,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: templates.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final tpl = templates[i];
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => showTransferDialogFromTemplate(context, tpl),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: Theme.of(context).colorScheme.primaryContainer),
                            color: Theme.of(context)
                                .colorScheme
                                .primaryContainer
                                .withValues(alpha: 0.3),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(tpl.label, style: const TextStyle(fontSize: 12)),
                              Text(tpl.amount.toStringAsFixed(0),
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 4),
              const TransactionRecordList(type: TransactionType.transfer),
            ],
          ),
        ),
      );
    });
  }
}

// Matches web's `exportBalance` (App.js:507-523) — CSV instead of a binary
// `.xlsx` for the same reason as record_list.dart's export (see
// lib/utils/csv_export.dart's doc comment): not re-introducing the exact
// dependency plans/008 already flags for removal on the web side.
Future<void> _exportBalanceCsv(
  List<BalanceRow> balanceData,
  Set<int> filterYears,
  Set<int> filterMonths,
) async {
  var totalIncome = 0.0;
  var totalExpense = 0.0;
  final rows = <List<Object?>>[];
  for (final row in balanceData) {
    totalIncome += row.income;
    totalExpense += row.expense;
    rows.add([row.dateKey, row.income, row.expense, row.income - row.expense]);
  }
  rows.add(['Total', totalIncome, totalExpense, totalIncome - totalExpense]);

  final csv = buildCsv(['Date', 'Income', 'Expense', 'Net'], rows);
  final ySuffix = filterYears.isEmpty ? 'all' : (filterYears.toList()..sort()).join('-');
  final mSuffix = filterMonths.isEmpty
      ? 'all'
      : (filterMonths.toList()..sort()).map((m) => m.toString().padLeft(2, '0')).join('-');
  await shareCsv(csv, 'balance-$ySuffix-$mSuffix.csv');
}
