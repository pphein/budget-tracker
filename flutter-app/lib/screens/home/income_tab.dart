import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/transaction_type.dart';
import '../../providers/filter_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../widgets/common/month_year_filter.dart';
import '../../widgets/reports/market_data_header.dart';
import '../../widgets/reports/tax_estimate_card.dart';
import '../../widgets/transactions/add_transaction_form.dart';
import '../../widgets/transactions/record_list.dart';
import '../../widgets/transactions/summary_header.dart';

/// Income tab: add-income form + filterable, date-sorted record list —
/// equivalent to the income half of the original App.js.
class IncomeTab extends ConsumerWidget {
  const IncomeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txnsAsync = ref.watch(transactionsProvider);
    final years = ref.watch(filterYearsProvider);
    final months = ref.watch(filterMonthsProvider);
    final taxSettings = ref.watch(taxSettingsProvider).valueOrNull;

    final periodTransactions = (txnsAsync.valueOrNull ?? []).where((t) {
      if (t.isDeleted) return false;
      final d = t.dateTime;
      if (years.isNotEmpty && !years.contains(d.year)) return false;
      if (months.isNotEmpty && !months.contains(d.month)) return false;
      return true;
    }).toList();

    return ListView(
      children: [
        const MonthYearFilterBar(),
        const MarketDataHeader(),
        SummaryHeader(periodTransactions: periodTransactions),
        const AddTransactionForm(type: TransactionType.income),
        // Tax card — income tab only, matching web (App.js:1298-1306).
        if (taxSettings?.enabled == true)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: TaxEstimateCard(
              transactions: periodTransactions,
              countryCode: taxSettings!.country,
              filterYears: years,
              filterMonths: months,
            ),
          ),
        const TransactionRecordList(type: TransactionType.income),
      ],
    );
  }
}
