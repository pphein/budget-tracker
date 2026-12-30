import 'dart:math';

import '../models/transaction.dart';
import '../models/transaction_type.dart';

class SavingsRateResult {
  final double rate;
  final double diff;
  final double income;
  final double expense;
  const SavingsRateResult(
      {required this.rate, required this.diff, required this.income, required this.expense});
}

double _sum(List<Txn> txns, TransactionType type) => txns
    .where((t) => !t.isDeleted && t.type == type)
    .fold(0.0, (s, t) => s + t.amount);

bool _inPeriod(Txn t, Set<int>? years, Set<int>? months) {
  final d = t.dateTime;
  if (years != null && years.isNotEmpty && !years.contains(d.year)) return false;
  if (months != null && months.isNotEmpty && !months.contains(d.month)) return false;
  return true;
}

/// [years]/[months] are 1-based filter selections (empty/null = "all").
/// The "previous period" is auto-derived: prior month if exactly one
/// year+month is selected, else prior year if exactly one year is selected.
SavingsRateResult? calcSavingsRate(
  List<Txn> transactions, {
  Set<int>? filterYears,
  Set<int>? filterMonths,
}) {
  final current = transactions.where((t) => _inPeriod(t, filterYears, filterMonths)).toList();
  final income = _sum(current, TransactionType.income);
  final expense = _sum(current, TransactionType.expense);
  if (income <= 0) return null;
  final rate = (income - expense) / income * 100;

  double? prevRate;
  if (filterYears?.length == 1 && filterMonths?.length == 1) {
    final y = filterYears!.first;
    final m = filterMonths!.first;
    final prevMonth = m == 1 ? 12 : m - 1;
    final prevYear = m == 1 ? y - 1 : y;
    final prev = transactions
        .where((t) => _inPeriod(t, {prevYear}, {prevMonth}))
        .toList();
    final pIncome = _sum(prev, TransactionType.income);
    final pExpense = _sum(prev, TransactionType.expense);
    if (pIncome > 0) prevRate = (pIncome - pExpense) / pIncome * 100;
  } else if (filterYears?.length == 1 && (filterMonths?.isEmpty ?? true)) {
    final y = filterYears!.first;
    final prev = transactions.where((t) => _inPeriod(t, {y - 1}, null)).toList();
    final pIncome = _sum(prev, TransactionType.income);
    final pExpense = _sum(prev, TransactionType.expense);
    if (pIncome > 0) prevRate = (pIncome - pExpense) / pIncome * 100;
  }

  return SavingsRateResult(
    rate: rate,
    diff: prevRate == null ? 0 : rate - prevRate,
    income: income,
    expense: expense,
  );
}

class IncomeStabilityResult {
  final List<double> monthlyIncome; // last 6 months, oldest first
  final List<bool> dips;
  final double average;
  final double trend; // % change last vs second-last month
  const IncomeStabilityResult({
    required this.monthlyIncome,
    required this.dips,
    required this.average,
    required this.trend,
  });
}

/// Needs ≥3 of the last 6 calendar months to have income > 0, else null.
IncomeStabilityResult? calcIncomeStability(List<Txn> transactions) {
  final now = DateTime.now();
  final months = List.generate(6, (i) {
    final d = DateTime(now.year, now.month - (5 - i), 1);
    return DateTime(d.year, d.month);
  });

  final monthlyIncome = months.map((m) {
    return transactions
        .where((t) =>
            !t.isDeleted &&
            t.type == TransactionType.income &&
            t.dateTime.year == m.year &&
            t.dateTime.month == m.month)
        .fold(0.0, (s, t) => s + t.amount);
  }).toList();

  final nonZeroCount = monthlyIncome.where((v) => v > 0).length;
  if (nonZeroCount < 3) return null;

  final average = monthlyIncome.reduce((a, b) => a + b) / monthlyIncome.length;
  final dips = monthlyIncome.map((v) => v < average * 0.8).toList();

  final last = monthlyIncome[monthlyIncome.length - 1];
  final secondLast = monthlyIncome[monthlyIncome.length - 2];
  final trend = secondLast == 0 ? 0.0 : (last - secondLast) / secondLast * 100;

  return IncomeStabilityResult(
    monthlyIncome: monthlyIncome,
    dips: dips,
    average: average,
    trend: trend,
  );
}

class BudgetAdherenceResult {
  final double score;
  final int overLimitCount;
  const BudgetAdherenceResult({required this.score, required this.overLimitCount});
}

BudgetAdherenceResult? calcBudgetAdherence(
    Map<String, double> expenseByTag, Map<String, double> limits) {
  final scored = limits.entries.where((e) => e.value > 0).toList();
  if (scored.isEmpty) return null;

  var total = 0.0;
  var overCount = 0;
  for (final entry in scored) {
    final spent = expenseByTag[entry.key] ?? 0;
    final pctOfLimit = spent / entry.value * 100;
    final score = spent <= entry.value ? 100.0 : max(0, 200 - pctOfLimit);
    total += score;
    if (spent > entry.value) overCount++;
  }

  return BudgetAdherenceResult(score: total / scored.length, overLimitCount: overCount);
}

class HealthScoreResult {
  final int score; // 0-100
  final String grade; // A-F
  const HealthScoreResult({required this.score, required this.grade});
}

double _savingsRateScore(double rate) {
  if (rate >= 20) return 100;
  if (rate >= 0) return 50 + (rate / 20) * 50;
  return max(0, 50 + rate); // decays below 0, floored at 0
}

HealthScoreResult calcHealthScore({
  SavingsRateResult? savingsRate,
  IncomeStabilityResult? incomeStability,
  BudgetAdherenceResult? budgetAdherence,
}) {
  final scores = <double>[];
  if (savingsRate != null) scores.add(_savingsRateScore(savingsRate.rate));
  if (incomeStability != null) {
    final flagCount = incomeStability.dips.where((d) => d).length;
    scores.add(max(0, 100 - flagCount * 20));
  }
  if (budgetAdherence != null) scores.add(budgetAdherence.score);

  final avg = scores.isEmpty ? 0.0 : scores.reduce((a, b) => a + b) / scores.length;
  final score = avg.round();
  final grade = score >= 90
      ? 'A'
      : score >= 80
          ? 'B'
          : score >= 70
              ? 'C'
              : score >= 60
                  ? 'D'
                  : 'F';
  return HealthScoreResult(score: score, grade: grade);
}
