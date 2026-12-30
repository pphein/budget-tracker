import 'package:intl/intl.dart';

/// Shared number formatting for the balance-tab report widgets — mirrors
/// the original app's `new Intl.NumberFormat().format(Math.round(n))`.
final NumberFormat _amountFmt = NumberFormat.decimalPattern();

String fmtAmount(num n) => _amountFmt.format(n.round());

String fmtPercent(double p) => '${p.toStringAsFixed(1)}%';

/// "YYYY-MM" key for a date, used to group/roll forward envelope budgets.
String monthKeyOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
