import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import 'report_format.dart';
import 'report_strings.dart';

/// Simple linear projection of this month's spend vs. days elapsed, only
/// shown when the active filter is pinned to exactly the current
/// year+month (matching the original BudgetForecast.js gating) — a null
/// return means "don't render".
class BudgetForecastData {
  final double expense;
  final double projected;
  final double remaining;
  final double totalLimit;
  final int elapsed;
  final int daysInMonth;
  const BudgetForecastData({
    required this.expense,
    required this.projected,
    required this.remaining,
    required this.totalLimit,
    required this.elapsed,
    required this.daysInMonth,
  });
}

BudgetForecastData? computeBudgetForecast({
  required List<Txn> transactions,
  required Set<int> filterYears,
  required Set<int> filterMonths,
  required Map<String, double> budgetLimits,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final year = today.year;
  final month = today.month;

  if (!(filterYears.length == 1 && filterYears.first == year)) return null;
  if (!(filterMonths.length == 1 && filterMonths.first == month)) return null;

  final daysInMonth = DateTime(year, month + 1, 0).day;
  final elapsed = today.day;

  final monthTx = transactions.where((t) {
    if (t.isDeleted) return false;
    final d = t.dateTime;
    return d.year == year && d.month == month;
  });

  final income = monthTx
      .where((t) => t.type == TransactionType.income)
      .fold<double>(0, (s, t) => s + t.amount);
  final expense = monthTx
      .where((t) => t.type == TransactionType.expense)
      .fold<double>(0, (s, t) => s + t.amount);
  final projected = elapsed > 0 ? (expense / elapsed) * daysInMonth : 0.0;
  final totalLimit = budgetLimits.values.fold<double>(0, (s, v) => s + v);

  return BudgetForecastData(
    expense: expense,
    projected: projected,
    remaining: income - expense,
    totalLimit: totalLimit,
    elapsed: elapsed,
    daysInMonth: daysInMonth,
  );
}

class BudgetForecastCard extends ConsumerWidget {
  final BudgetForecastData data;
  const BudgetForecastCard({super.key, required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overPace = data.totalLimit > 0 && data.projected > data.totalLimit;
    final dayPct = data.daysInMonth > 0 ? data.elapsed / data.daysInMonth * 100 : 0.0;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${rt(ref, 'forecast.title')} — ${rt(ref, 'forecast.day')} ${data.elapsed}/${data.daysInMonth}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _stat(context, rt(ref, 'forecast.spent'), fmtAmount(data.expense), Colors.red),
                ),
                Expanded(
                  child: _stat(
                    context,
                    rt(ref, 'forecast.projected'),
                    fmtAmount(data.projected),
                    overPace ? Colors.red : scheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _stat(
                    context,
                    rt(ref, 'forecast.remaining'),
                    fmtAmount(data.remaining),
                    data.remaining >= 0 ? Colors.green : Colors.red,
                  ),
                ),
                if (data.totalLimit > 0)
                  Expanded(
                    child: _stat(context, rt(ref, 'forecast.limit'), fmtAmount(data.totalLimit),
                        scheme.onSurface),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(rt(ref, 'forecast.progress'),
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (dayPct / 100).clamp(0, 1),
                minHeight: 6,
                backgroundColor: scheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation(scheme.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
