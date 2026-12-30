import 'package:intl/intl.dart';

import '../../models/transaction.dart';
import '../../models/transaction_type.dart';

final NumberFormat intFmt = NumberFormat.decimalPattern();

String fmtAmt(num n) => intFmt.format(n.round());
String fmtAbs(num n) => intFmt.format(n.abs().round());

/// Compact notation (1.2K / 3.4M / 5.6B) — mirrors web's
/// `Intl.NumberFormat('en-US', { notation: 'compact', maximumFractionDigits: 1 })`.
String fmtCompact(num n) {
  final v = n.toDouble();
  if (v.abs() >= 1000000000) return '${(v / 1000000000).toStringAsFixed(1)}B';
  if (v.abs() >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
  if (v.abs() >= 1000) return '${(v / 1000).toStringAsFixed(1)}K';
  return v.toStringAsFixed(0);
}

const List<String> kMonthAbbrev = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];
const List<String> kDayAbbrev = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

String monthLabel(int year, int month) => '${kMonthAbbrev[month - 1]} $year';
String monthKeyOf(int year, int month) => '$year-${month.toString().padLeft(2, '0')}';

/// Builds the last [n] month keys ("YYYY-MM"), oldest first, ending with the
/// current calendar month.
List<String> pastMonthKeys(int n) {
  final now = DateTime.now();
  return List.generate(n, (i) {
    final d = DateTime(now.year, now.month - (n - 1 - i), 1);
    return monthKeyOf(d.year, d.month);
  });
}

double sumByType(List<Txn> txns, TransactionType type) => txns
    .where((t) => !t.isDeleted && t.type == type)
    .fold(0.0, (s, t) => s + t.amount);

bool inYearMonthFilter(Txn t, Set<int> years, Set<int> months) {
  final d = t.dateTime;
  if (years.isNotEmpty && !years.contains(d.year)) return false;
  if (months.isNotEmpty && !months.contains(d.month)) return false;
  return true;
}

List<Txn> filterByYearMonth(List<Txn> txns, Set<int> years, Set<int> months) =>
    txns.where((t) => !t.isDeleted && inYearMonthFilter(t, years, months)).toList();
