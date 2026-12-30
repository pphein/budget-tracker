import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/t.dart';
import '../../models/tag.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../utils/financial_health.dart';
import '../../utils/tag_colors.dart';
import 'report_utils.dart';

Tag? _tagByName(List<Tag> tags, String name) {
  for (final t in tags) {
    if (t.name == name) return t;
  }
  return null;
}

/// Shared compact-card chrome — a title row + body, matching the original
/// app's small white/gray-900 rounded-xl cards.
class InsightCard extends StatelessWidget {
  final Widget? title;
  final Widget child;
  final EdgeInsetsGeometry padding;
  const InsightCard({
    super.key,
    this.title,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[title!, const SizedBox(height: 10)],
            child,
          ],
        ),
      ),
    );
  }
}

Widget cardLabel(BuildContext context, String text) => Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            letterSpacing: 0.5,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
    );

// ───────────────────────── Month comparison ─────────────────────────

class MonthComparisonCard extends ConsumerWidget {
  final List<Txn> transactions;
  final Set<int> filterYears;
  final Set<int> filterMonths;
  const MonthComparisonCard({
    super.key,
    required this.transactions,
    required this.filterYears,
    required this.filterMonths,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    List<Txn> filter(Set<int> years, Set<int> months) =>
        transactions.where((t) => !t.isDeleted && inYearMonthFilter(t, years, months)).toList();

    List<Txn> currTx, prevTx;
    String currLabel, prevLabel;

    if (filterMonths.length == 1 && filterYears.length == 1) {
      final m = filterMonths.first, y = filterYears.first;
      final pm = m == 1 ? 12 : m - 1;
      final py = m == 1 ? y - 1 : y;
      currTx = filter({y}, {m});
      prevTx = filter({py}, {pm});
      currLabel = '${kMonthAbbrev[m - 1]} $y';
      prevLabel = '${kMonthAbbrev[pm - 1]} $py';
    } else if (filterYears.length == 1 && filterMonths.isEmpty) {
      final y = filterYears.first;
      currTx = filter({y}, {});
      prevTx = filter({y - 1}, {});
      currLabel = '$y';
      prevLabel = '${y - 1}';
    } else {
      return const SizedBox.shrink();
    }

    double income(List<Txn> t) => sumByType(t, TransactionType.income);
    double expense(List<Txn> t) => sumByType(t, TransactionType.expense);

    final rows = [
      ('Income', income(currTx), income(prevTx), (double c, double p) => c >= p, Colors.green),
      ('Expense', expense(currTx), expense(prevTx), (double c, double p) => c <= p, Colors.red),
      (
        'Net',
        income(currTx) - expense(currTx),
        income(prevTx) - expense(prevTx),
        (double c, double p) => c >= p,
        Theme.of(context).colorScheme.primary,
      ),
    ];

    final scheme = Theme.of(context).colorScheme;

    return InsightCard(
      title: cardLabel(context, 'Period Comparison'),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.2)},
        children: [
          TableRow(children: [
            const SizedBox(),
            Text(currLabel, textAlign: TextAlign.right, style: Theme.of(context).textTheme.labelSmall),
            Text(prevLabel, textAlign: TextAlign.right, style: Theme.of(context).textTheme.labelSmall),
            Text('Change', textAlign: TextAlign.right, style: Theme.of(context).textTheme.labelSmall),
          ]),
          for (final (label, cval, pval, good, color) in rows)
            TableRow(children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(label, style: Theme.of(context).textTheme.bodySmall),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(fmtAmt(cval),
                    textAlign: TextAlign.right,
                    style: TextStyle(fontWeight: FontWeight.bold, color: color)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(fmtAmt(pval),
                    textAlign: TextAlign.right, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Builder(builder: (context) {
                  if (pval == 0) {
                    return Text('—', textAlign: TextAlign.right, style: TextStyle(color: scheme.outline));
                  }
                  final delta = ((cval - pval) / pval * 100).abs().round();
                  final isGood = good(cval, pval);
                  final arrow = cval >= pval ? '▲' : '▼';
                  return Text('$arrow $delta%',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          color: isGood ? Colors.green : Colors.red,
                          fontSize: 12,
                          fontWeight: FontWeight.w600));
                }),
              ),
            ]),
        ],
      ),
    );
  }
}

// ───────────────────────── Spending insights ─────────────────────────

class SpendingInsightsCard extends ConsumerWidget {
  final List<Txn> transactions;
  const SpendingInsightsCard({super.key, required this.transactions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final cy = now.year, cm = now.month;
    final ly = cm == 1 ? cy - 1 : cy;
    final lm = cm == 1 ? 12 : cm - 1;

    bool inMonth(Txn t, int y, int m) => t.dateTime.year == y && t.dateTime.month == m;

    final live = transactions.where((t) => !t.isDeleted).toList();
    final thisExp = live.where((t) => t.type == TransactionType.expense && inMonth(t, cy, cm)).toList();
    final lastExp = live.where((t) => t.type == TransactionType.expense && inMonth(t, ly, lm)).toList();
    final thisInc = live.where((t) => t.type == TransactionType.income && inMonth(t, cy, cm)).toList();
    final lastInc = live.where((t) => t.type == TransactionType.income && inMonth(t, ly, lm)).toList();

    double sum(List<Txn> l) => l.fold(0.0, (s, t) => s + t.amount);
    final expTotal = sum(thisExp), lastExpT = sum(lastExp);
    final incTotal = sum(thisInc), lastIncT = sum(lastInc);

    double? pct(double cur, double prev) => prev > 0 ? (cur - prev) / prev * 100 : null;
    final expPct = pct(expTotal, lastExpT);
    final incPct = pct(incTotal, lastIncT);

    if (thisExp.isEmpty && thisInc.isEmpty) return const SizedBox.shrink();

    final tagTotals = <String, double>{};
    for (final t in thisExp) {
      tagTotals[t.tag] = (tagTotals[t.tag] ?? 0) + t.amount;
    }
    final sortedTags = tagTotals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topTag = sortedTags.isNotEmpty ? sortedTags.first : null;
    final savingsRate = incTotal > 0 ? (incTotal - expTotal) / incTotal * 100 : null;

    final scheme = Theme.of(context).colorScheme;

    // For expenses, a rise is bad (red); for income, a rise is good (green).
    Widget statBox(String label, double value, Color color, double? trendPct, String trendSuffix,
            {required bool risingIsBad}) =>
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 2),
                Text(fmtAmt(value),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
                if (trendPct != null)
                  Builder(builder: (context) {
                    final isGood = risingIsBad ? trendPct <= 0 : trendPct >= 0;
                    final trendColor = isGood ? Colors.green : Colors.red;
                    return Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(trendPct > 0 ? Icons.trending_up : Icons.trending_down,
                              size: 13, color: trendColor),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text('${trendPct.abs().toStringAsFixed(1)}% $trendSuffix',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: trendColor),
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        );

    return InsightCard(
      title: Text('Spending Insights · ${monthLabel(cy, cm)}',
          style: TextStyle(fontWeight: FontWeight.w600, color: scheme.primary)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              statBox(
                  'Expenses', expTotal, Colors.red, expPct, 'vs ${monthLabel(ly, lm)}', risingIsBad: true),
              const SizedBox(width: 8),
              statBox(
                  'Income', incTotal, Colors.green, incPct, 'vs ${monthLabel(ly, lm)}', risingIsBad: false),
            ],
          ),
          const SizedBox(height: 10),
          if (topTag != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Top expense', style: Theme.of(context).textTheme.bodySmall),
                  Row(children: [
                    Text(topTag.key, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 6),
                    Text(fmtAmt(topTag.value),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.red)),
                  ]),
                ],
              ),
            ),
          if (savingsRate != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Savings rate', style: Theme.of(context).textTheme.bodySmall),
                  Text('${savingsRate.toStringAsFixed(1)}%',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: savingsRate >= 0 ? scheme.primary : Colors.red)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────── Income stability ─────────────────────────

class IncomeStabilityCardW extends ConsumerWidget {
  final List<Txn> transactions;
  const IncomeStabilityCardW({super.key, required this.transactions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = calcIncomeStability(transactions);
    if (data == null) return const SizedBox.shrink();

    final now = DateTime.now();
    final months = List.generate(6, (i) => DateTime(now.year, now.month - (5 - i), 1));
    final max = data.monthlyIncome.isEmpty
        ? 0.0
        : data.monthlyIncome.reduce((a, b) => a > b ? a : b);
    final flagCount = data.dips.where((d) => d).length;

    return InsightCard(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          cardLabel(context, 'Income Stability (6 mo)'),
          if (flagCount > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.warning_amber_rounded, size: 14, color: Colors.amber),
                const SizedBox(width: 3),
                Text('$flagCount dip${flagCount > 1 ? 's' : ''} detected',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.amber)),
              ],
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 48,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(months.length, (i) {
                final h = max > 0 ? (data.monthlyIncome[i] / max) : 0.0;
                final flagged = data.dips[i];
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FractionallySizedBox(
                      heightFactor: h.clamp(0.0, 1.0),
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        decoration: BoxDecoration(
                          color: flagged ? Colors.amber : Colors.green,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          Row(
            children: months
                .map((m) => Expanded(
                      child: Text(kMonthAbbrev[m.month - 1],
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('6-mo avg: ${fmtAmt(data.average)}', style: Theme.of(context).textTheme.labelSmall),
              if (data.monthlyIncome.last > 0)
                Text(
                  '${data.trend >= 0 ? '▲' : '▼'} ${data.trend.abs().toStringAsFixed(0)}% vs last mo',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: data.trend >= 0 ? Colors.green : Colors.red),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Savings rate ─────────────────────────

class SavingsRateCardW extends ConsumerWidget {
  final List<Txn> transactions;
  final Set<int> filterYears;
  final Set<int> filterMonths;
  const SavingsRateCardW({
    super.key,
    required this.transactions,
    required this.filterYears,
    required this.filterMonths,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result =
        calcSavingsRate(transactions, filterYears: filterYears, filterMonths: filterMonths);
    if (result == null) return const SizedBox.shrink();
    final rate = result.rate;

    final color = rate >= 20 ? Colors.green : (rate >= 0 ? Colors.amber.shade700 : Colors.red);
    final label = rate >= 20
        ? 'Great savings habit!'
        : rate >= 0
            ? 'Saving, but could be higher'
            : 'Spending exceeds income';

    return InsightCard(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          cardLabel(context, 'Savings Rate'),
          if (result.diff != 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(result.diff >= 0 ? Icons.trending_up : Icons.trending_down,
                    size: 13, color: result.diff >= 0 ? Colors.green : Colors.red),
                Text('${result.diff.abs().toStringAsFixed(1)}% vs prev',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: result.diff >= 0 ? Colors.green : Colors.red)),
              ],
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(rate.toStringAsFixed(1), style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
              Text('%', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (rate.abs() / 100).clamp(0, 1),
              minHeight: 7,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

// ───────────────────────── Health score ─────────────────────────

class HealthScoreCardW extends ConsumerWidget {
  final List<Txn> transactions;
  final Set<int> filterYears;
  final Set<int> filterMonths;
  final Map<String, double> budgetLimits;
  const HealthScoreCardW({
    super.key,
    required this.transactions,
    required this.filterYears,
    required this.filterMonths,
    required this.budgetLimits,
  });

  static const _gradeColor = {
    'A': Colors.green,
    'B': Colors.green,
    'C': Colors.amber,
    'D': Colors.orange,
    'F': Colors.red,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savingsRate =
        calcSavingsRate(transactions, filterYears: filterYears, filterMonths: filterMonths);
    final incomeStability = calcIncomeStability(transactions);

    final expenseByTag = <String, double>{};
    for (final t in transactions) {
      if (t.isDeleted || t.type != TransactionType.expense) continue;
      if (!inYearMonthFilter(t, filterYears, filterMonths)) continue;
      expenseByTag[t.tag] = (expenseByTag[t.tag] ?? 0) + t.amount;
    }
    final budgetAdherence = calcBudgetAdherence(expenseByTag, budgetLimits);

    if (savingsRate == null && incomeStability == null && budgetAdherence == null) {
      return const SizedBox.shrink();
    }

    final health = calcHealthScore(
      savingsRate: savingsRate,
      incomeStability: incomeStability,
      budgetAdherence: budgetAdherence,
    );

    return InsightCard(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(t(ref, 'health.title'),
              style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(health.grade,
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: _gradeColor[health.grade] ?? Colors.grey)),
              const SizedBox(width: 4),
              Text('${health.score}/100', style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (savingsRate != null) _healthRow(context, t(ref, 'health.savingsRate'), '${savingsRate.rate.toStringAsFixed(1)}%'),
          if (incomeStability != null)
            _healthRow(
              context,
              t(ref, 'health.incomeStability'),
              incomeStability.dips.where((d) => d).isEmpty
                  ? t(ref, 'health.stable')
                  : () {
                      final n = incomeStability.dips.where((d) => d).length;
                      return '$n dip${n > 1 ? 's' : ''} (6 mo)';
                    }(),
            ),
          if (budgetAdherence != null)
            _healthRow(
              context,
              t(ref, 'health.budgetAdherence'),
              _limitsWithin(budgetAdherence, budgetLimits),
            ),
        ],
      ),
    );
  }

  String _limitsWithin(BudgetAdherenceResult r, Map<String, double> limits) {
    final totalCount = limits.values.where((v) => v > 0).length;
    return '${totalCount - r.overLimitCount}/$totalCount within limit';
  }

  Widget _healthRow(BuildContext context, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            Text(value, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

// ───────────────────────── Habits ─────────────────────────

class HabitsCardW extends ConsumerWidget {
  final List<Txn> transactions;
  const HabitsCardW({super.key, required this.transactions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = transactions.where((t) => !t.isDeleted).toList();
    if (live.isEmpty) return const SizedBox.shrink();

    final now = DateTime.now();

    // Saving streak: consecutive past days where net >= 0.
    final byDate = <String, (double, double)>{};
    for (final t in live) {
      final d = t.dateTime;
      final key = '${d.year}-${d.month}-${d.day}';
      final cur = byDate[key] ?? (0.0, 0.0);
      if (t.type == TransactionType.income) {
        byDate[key] = (cur.$1 + t.amount, cur.$2);
      } else if (t.type == TransactionType.expense) {
        byDate[key] = (cur.$1, cur.$2 + t.amount);
      }
    }
    var streak = 0;
    var check = DateTime(now.year, now.month, now.day);
    for (var i = 0; i < 365; i++) {
      final key = '${check.year}-${check.month}-${check.day}';
      final day = byDate[key];
      if (day == null) break;
      if (day.$1 >= day.$2) {
        streak++;
      } else {
        break;
      }
      check = check.subtract(const Duration(days: 1));
    }

    final ago30 = now.subtract(const Duration(days: 30));
    final exp30 = live
        .where((t) => t.type == TransactionType.expense && t.dateTime.isAfter(ago30))
        .fold(0.0, (s, t) => s + t.amount);
    final avgDaily = exp30 / 30;

    final ago90 = now.subtract(const Duration(days: 90));
    final dowTotals = List<double>.filled(7, 0);
    for (final t in live) {
      if (t.type == TransactionType.expense && t.dateTime.isAfter(ago90)) {
        dowTotals[t.dateTime.weekday % 7] += t.amount;
      }
    }
    var topDow = 0;
    for (var i = 1; i < 7; i++) {
      if (dowTotals[i] > dowTotals[topDow]) topDow = i;
    }

    final byMonth = <String, (double, double)>{};
    for (final t in live) {
      final key = monthKeyOf(t.dateTime.year, t.dateTime.month);
      final cur = byMonth[key] ?? (0.0, 0.0);
      if (t.type == TransactionType.income) {
        byMonth[key] = (cur.$1 + t.amount, cur.$2);
      } else if (t.type == TransactionType.expense) {
        byMonth[key] = (cur.$1, cur.$2 + t.amount);
      }
    }
    String? bestMonth;
    var bestNet = double.negativeInfinity;
    byMonth.forEach((k, v) {
      final net = v.$1 - v.$2;
      if (net > bestNet) {
        bestNet = net;
        bestMonth = k;
      }
    });

    final scheme = Theme.of(context).colorScheme;

    Widget tile(String value, String label, {IconData? icon, Color? color}) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: color ?? Colors.orange, size: 22),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(value,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color),
                          overflow: TextOverflow.ellipsis),
                      Text(label, style: Theme.of(context).textTheme.labelSmall, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

    return InsightCard(
      title: Text('Habits', style: TextStyle(fontWeight: FontWeight.w600, color: scheme.primary)),
      child: Column(
        children: [
          Row(children: [
            tile('$streak day${streak != 1 ? 's' : ''}', 'saving streak', icon: Icons.local_fire_department),
            const SizedBox(width: 8),
            tile(fmtCompact(avgDaily), 'avg spend/day (30d)'),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            tile(kDayAbbrev[topDow], 'highest spend day'),
            const SizedBox(width: 8),
            if (bestMonth != null)
              tile(_shortMonthYear(bestMonth!), 'best saving month', color: scheme.primary)
            else
              const Expanded(child: SizedBox()),
          ]),
        ],
      ),
    );
  }

  String _shortMonthYear(String yearMonth) {
    final parts = yearMonth.split('-');
    final y = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    return '${kMonthAbbrev[m - 1]} ${(y % 100).toString().padLeft(2, '0')}';
  }
}

// ───────────────────────── Recurring vs one-off ─────────────────────────

class RecurringVsOneOffCardW extends ConsumerWidget {
  final List<Txn> transactions;
  final Set<int> filterYears;
  final Set<int> filterMonths;
  final Set<String> recurringTags;
  const RecurringVsOneOffCardW({
    super.key,
    required this.transactions,
    required this.filterYears,
    required this.filterMonths,
    required this.recurringTags,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (recurringTags.isEmpty) return const SizedBox.shrink();
    final filtered = transactions
        .where((t) => !t.isDeleted && t.type == TransactionType.expense)
        .where((t) => inYearMonthFilter(t, filterYears, filterMonths))
        .toList();
    if (filtered.isEmpty) return const SizedBox.shrink();

    var fixed = 0.0, variable = 0.0;
    for (final t in filtered) {
      if (recurringTags.contains(t.tag)) {
        fixed += t.amount;
      } else {
        variable += t.amount;
      }
    }
    final total = fixed + variable;
    if (total == 0) return const SizedBox.shrink();
    final fixedPct = fixed / total * 100;
    final scheme = Theme.of(context).colorScheme;

    return InsightCard(
      title: cardLabel(context, 'Fixed vs Variable Expenses'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  Expanded(flex: fixedPct.round().clamp(1, 99), child: Container(color: scheme.primary)),
                  Expanded(
                      flex: (100 - fixedPct.round()).clamp(1, 99),
                      child: Container(color: Colors.orange.shade300)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _legendItem(context, scheme.primary, 'Fixed (recurring)', fixed, fixedPct)),
              Expanded(
                  child: _legendItem(
                      context, Colors.orange.shade300, 'Variable', variable, 100 - fixedPct)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendItem(BuildContext context, Color color, String label, double amount, double pct) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 3), color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelSmall),
                Text('${fmtAmt(amount)} (${pct.toStringAsFixed(0)}%)',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      );
}

// ───────────────────────── Top spending tags ─────────────────────────

class TopSpendingTagsCardW extends ConsumerWidget {
  final List<Txn> transactions;
  final List<Tag> tags;
  final Set<int> filterYears;
  final Set<int> filterMonths;
  const TopSpendingTagsCardW({
    super.key,
    required this.transactions,
    required this.tags,
    required this.filterYears,
    required this.filterMonths,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtered = transactions
        .where((t) => !t.isDeleted && t.type == TransactionType.expense)
        .where((t) => inYearMonthFilter(t, filterYears, filterMonths))
        .toList();

    final map = <String, double>{};
    for (final t in filtered) {
      map[t.tag] = (map[t.tag] ?? 0) + t.amount;
    }
    final total = map.values.fold(0.0, (s, v) => s + v);
    final items = map.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = items.take(7).toList();
    if (top.isEmpty) return const SizedBox.shrink();
    final max = top.first.value;

    return InsightCard(
      title: cardLabel(context, 'Top Spending Categories'),
      child: Column(
        children: List.generate(top.length, (i) {
          final e = top[i];
          final tagObj = _tagByName(tags, e.key);
          final color = tagObj != null ? colorForTagIndex(tagObj.colorIndex) : Colors.red.shade300;
          final pctOf = total > 0 ? e.value / total * 100 : 0.0;
          final barW = max > 0 ? e.value / max : 0.0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text('${i + 1}', style: Theme.of(context).textTheme.labelSmall),
                          const SizedBox(width: 6),
                          Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                          const SizedBox(width: 6),
                          Expanded(child: Text(e.key, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
                        ],
                      ),
                    ),
                    Text('${pctOf.toStringAsFixed(0)}%  ', style: Theme.of(context).textTheme.labelSmall),
                    Text(fmtAmt(e.value), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: barW.clamp(0, 1),
                    minHeight: 5,
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                    color: color,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
