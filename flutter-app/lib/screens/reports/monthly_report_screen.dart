import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/filter_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../widgets/reports/report_utils.dart';

class _MonthKey {
  final int year;
  final int month;
  const _MonthKey(this.year, this.month);
}

/// Full single-month report (summary + category breakdown + trend + 12-mo
/// balance table) with PDF export — equivalent to the original app's
/// MonthlyReportModal.js. Reachable from the Balance tab's "Monthly Report"
/// button.
class MonthlyReportScreen extends ConsumerStatefulWidget {
  const MonthlyReportScreen({super.key});

  @override
  ConsumerState<MonthlyReportScreen> createState() => _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends ConsumerState<MonthlyReportScreen> {
  String? _trendTag;
  bool _exporting = false;
  bool _printing = false;

  /// Mirrors web's rule: with multiple years/months selected, report on the
  /// latest combo rather than falling back to today's real month; only fall
  /// back to "today" when the filter is fully empty ("all years"/"all
  /// months"). `comboCount` is 0 when there was no active filter to begin
  /// with (so the caller can tell "fell back to today" apart from "filter
  /// selected exactly one month").
  (_MonthKey, int) _reportMonth(Set<int> filterYears, Set<int> filterMonths) {
    if (filterYears.isEmpty || filterMonths.isEmpty) {
      final now = DateTime.now();
      return (_MonthKey(now.year, now.month), 0);
    }
    final combos = <_MonthKey>[];
    for (final y in filterYears) {
      for (final m in filterMonths) {
        combos.add(_MonthKey(y, m));
      }
    }
    combos.sort((a, b) => a.year != b.year ? a.year - b.year : a.month - b.month);
    return (combos.last, combos.length);
  }

  @override
  Widget build(BuildContext context) {
    final transactions = (ref.watch(transactionsProvider).valueOrNull ?? [])
        .where((t) => !t.isDeleted)
        .toList();
    final filterYears = ref.watch(filterYearsProvider);
    final filterMonths = ref.watch(filterMonthsProvider);
    final (rm, comboCount) = _reportMonth(filterYears, filterMonths);
    final cy = rm.year, cm = rm.month;
    final multipleSelected = comboCount > 1;

    bool inMonth(Txn t, int y, int m) => t.dateTime.year == y && t.dateTime.month == m;
    final thisMonth = transactions.where((t) => inMonth(t, cy, cm)).toList();
    final txCount = thisMonth.length;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Report', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            Text('${monthLabel(cy, cm)} · $txCount transaction${txCount != 1 ? 's' : ''}',
                style: const TextStyle(fontSize: 11, color: Colors.white70)),
            if (multipleSelected)
              Text('Showing the latest of $comboCount selected months',
                  style: const TextStyle(fontSize: 10, color: Colors.white60)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Print',
            icon: _printing
                ? const SizedBox(
                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.print),
            onPressed: _printing ? null : () => _print(transactions, cy, cm),
          ),
          IconButton(
            tooltip: 'PDF',
            icon: _exporting
                ? const SizedBox(
                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.ios_share),
            onPressed: _exporting ? null : () => _export(transactions, cy, cm),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (thisMonth.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text('No transactions in ${monthLabel(cy, cm)}.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline)),
            )
          else ...[
            _sectionTitle(context, 'Spending Insights'),
            _buildInsights(context, transactions, cy, cm),
            const SizedBox(height: 16),
            _sectionTitle(context, 'Spending Habits'),
            _buildHabits(context, transactions, cy, cm),
            const SizedBox(height: 16),
          ],
          _sectionTitle(context, 'Expense Breakdown'),
          _buildBreakdown(context, thisMonth),
          const SizedBox(height: 16),
          () {
            final trendTag = _resolveTrendTag(transactions, cy, cm);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(context,
                    trendTag != null ? 'Category Trend (12 months) — $trendTag' : 'Category Trend (12 months)'),
                _buildTrend(context, transactions, cy, cm, trendTag),
              ],
            );
          }(),
          const SizedBox(height: 16),
          _sectionTitle(context, 'Balance (12 months)'),
          _buildBalanceTable(context, transactions, cy, cm),
        ],
      ),
    );
  }

  /// This month's top-spending expense tag (falls back to the first
  /// alphabetical expense tag when nothing was spent this month, or when
  /// the top tag has since been renamed/removed from the overall tag list).
  String? _resolveTrendTag(List<Txn> transactions, int cy, int cm) {
    final expenseTags = {for (final t in transactions)
          if (t.type == TransactionType.expense) t.tag}
        .toList()
      ..sort();
    if (expenseTags.isEmpty) return null;

    bool inMonth(Txn t, int y, int m) => t.dateTime.year == y && t.dateTime.month == m;
    final tagTotals = <String, double>{};
    for (final t in transactions) {
      if (t.type == TransactionType.expense && inMonth(t, cy, cm)) {
        tagTotals[t.tag] = (tagTotals[t.tag] ?? 0) + t.amount;
      }
    }
    final sorted = tagTotals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topExpTag = sorted.isNotEmpty ? sorted.first.key : null;
    final defaultTag = (topExpTag != null && expenseTags.contains(topExpTag)) ? topExpTag : expenseTags.first;
    return _trendTag ?? defaultTag;
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Container(width: 4, height: 16, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text(title.toUpperCase(),
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
          ],
        ),
      );

  // ── Spending insights ──
  Widget _buildInsights(BuildContext context, List<Txn> transactions, int cy, int cm) {
    final ly = cm == 1 ? cy - 1 : cy, lm = cm == 1 ? 12 : cm - 1;
    bool inMonth(Txn t, int y, int m) => t.dateTime.year == y && t.dateTime.month == m;
    final thisMonth = transactions.where((t) => inMonth(t, cy, cm)).toList();
    final lastMonth = transactions.where((t) => inMonth(t, ly, lm)).toList();

    final income = sumByType(thisMonth, TransactionType.income);
    final expense = sumByType(thisMonth, TransactionType.expense);
    final lastInc = sumByType(lastMonth, TransactionType.income);
    final lastExp = sumByType(lastMonth, TransactionType.expense);
    final net = income - expense;
    final savings = income > 0 ? net / income * 100 : null;
    final incPct = lastInc > 0 ? (income - lastInc) / lastInc * 100 : null;
    final expPct = lastExp > 0 ? (expense - lastExp) / lastExp * 100 : null;

    final transfers = thisMonth.where((t) => t.type == TransactionType.transfer).toList();
    final transferTotal = transfers.fold(0.0, (s, t) => s + t.amount);

    return Column(
      children: [
        Row(children: [
          Expanded(child: _statCard(context, 'Income', fmtAmt(income), Colors.green, incPct)),
          const SizedBox(width: 8),
          Expanded(child: _statCard(context, 'Expense', fmtAmt(expense), Colors.red, expPct)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: _statCard(context, 'Net', '${net < 0 ? '-' : ''}${fmtAmt(net)}',
                  net >= 0 ? Theme.of(context).colorScheme.primary : Colors.red, null)),
          const SizedBox(width: 8),
          Expanded(
              child: _statCard(context, 'Savings Rate', savings != null ? '${savings.toStringAsFixed(1)}%' : '—',
                  savings != null && savings >= 0 ? Theme.of(context).colorScheme.primary : Colors.red, null)),
        ]),
        if (transfers.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Transferred this month', style: Theme.of(context).textTheme.labelSmall),
                Text('${fmtAmt(transferTotal)} · ${transfers.length}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _statCard(BuildContext context, String label, String value, Color color, double? sub) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          border: Border.all(color: color.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
            if (sub != null)
              Text('${sub >= 0 ? '+' : ''}${sub.toStringAsFixed(1)}% vs prev',
                  style: TextStyle(fontSize: 11, color: sub >= 0 ? Colors.green : Colors.red)),
          ],
        ),
      );

  // ── Habits ──
  Widget _buildHabits(BuildContext context, List<Txn> transactions, int cy, int cm) {
    final daysInReportMonth = DateTime(cy, cm + 1, 0).day;
    final now = DateTime.now();
    final isCurrentRealMonth = cy == now.year && cm == now.month;
    final daysElapsed = isCurrentRealMonth ? now.day : daysInReportMonth;

    bool inMonth(Txn t, int y, int m) => t.dateTime.year == y && t.dateTime.month == m;
    final thisMonth = transactions.where((t) => inMonth(t, cy, cm)).toList();
    final expense = sumByType(thisMonth, TransactionType.expense);
    final avgDaily = expense / daysElapsed;

    var streak = 0;
    for (var i = 0; i < 12; i++) {
      var y = cy, m = cm - i;
      while (m <= 0) {
        m += 12;
        y -= 1;
      }
      final inc = sumByType(transactions.where((t) => inMonth(t, y, m)).toList(), TransactionType.income);
      final exp = sumByType(transactions.where((t) => inMonth(t, y, m)).toList(), TransactionType.expense);
      if (inc - exp > 0) {
        streak++;
      } else {
        break;
      }
    }

    final dayTotals = List<double>.filled(7, 0);
    for (final t in thisMonth) {
      if (t.type == TransactionType.expense) dayTotals[t.dateTime.weekday % 7] += t.amount;
    }
    var peakIdx = 0;
    for (var i = 1; i < 7; i++) {
      if (dayTotals[i] > dayTotals[peakIdx]) peakIdx = i;
    }
    final peakDay = dayTotals[peakIdx] > 0 ? kDayAbbrev[peakIdx] : '—';

    final tagTotals = <String, double>{};
    for (final t in thisMonth) {
      if (t.type == TransactionType.expense) tagTotals[t.tag] = (tagTotals[t.tag] ?? 0) + t.amount;
    }
    final sortedTags = tagTotals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topTag = sortedTags.isNotEmpty ? sortedTags.first.key : '—';

    String bestMonth = '—';
    var bestNet = double.negativeInfinity;
    for (var i = 0; i < 12; i++) {
      var y = cy, m = cm - i;
      while (m <= 0) {
        m += 12;
        y -= 1;
      }
      final inc = sumByType(transactions.where((t) => inMonth(t, y, m)).toList(), TransactionType.income);
      final exp = sumByType(transactions.where((t) => inMonth(t, y, m)).toList(), TransactionType.expense);
      if (inc - exp > bestNet) {
        bestNet = inc - exp;
        bestMonth = monthLabel(y, m);
      }
    }

    final items = [
      ('Saving Streak', '$streak month${streak != 1 ? 's' : ''}', Theme.of(context).colorScheme.primary),
      (isCurrentRealMonth ? 'Avg Daily (MTD)' : 'Avg Daily', '${fmtCompact(avgDaily)} MMK',
          Theme.of(context).colorScheme.onSurface),
      ('Peak Spend Day', peakDay, Theme.of(context).colorScheme.onSurface),
      ('Top Expense Category', topTag, Colors.red),
      ('Best Saving Month', bestMonth, Colors.green),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 2.4,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: items
          .map((e) => Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(e.$2,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: e.$3),
                        overflow: TextOverflow.ellipsis),
                    Text(e.$1, style: Theme.of(context).textTheme.labelSmall, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ))
          .toList(),
    );
  }

  // ── Expense breakdown ──
  List<MapEntry<String, double>> _breakdownRows(List<Txn> thisMonth) {
    final tagTotals = <String, double>{};
    for (final t in thisMonth) {
      if (t.type == TransactionType.expense) tagTotals[t.tag] = (tagTotals[t.tag] ?? 0) + t.amount;
    }
    final sorted = tagTotals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.take(6).toList();
    final rest = sorted.skip(6).toList();
    if (rest.isEmpty) return top;
    final restTotal = rest.fold(0.0, (s, e) => s + e.value);
    return [...top, MapEntry('Other (${rest.length})', restTotal)];
  }

  Widget _buildBreakdown(BuildContext context, List<Txn> thisMonth) {
    final rows = _breakdownRows(thisMonth);
    if (rows.isEmpty) return const SizedBox.shrink();
    final expense = sumByType(thisMonth, TransactionType.expense);
    final maxVal = rows.map((e) => e.value).reduce((a, b) => a > b ? a : b);

    return Column(
      children: [
        SizedBox(
          height: rows.length * 32.0 + 16,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxVal * 1.15,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (v, meta) {
                      final i = v.round();
                      if (i < 0 || i >= rows.length) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(rows[i].key, style: const TextStyle(fontSize: 8), overflow: TextOverflow.ellipsis),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < rows.length; i++)
                  BarChartGroupData(x: i, barRods: [
                    BarChartRodData(
                      toY: rows[i].value,
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 1 - i * 0.1),
                      width: 18,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Table(
          border: TableBorder.all(color: Theme.of(context).colorScheme.outlineVariant, width: 0.5),
          columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(1.4), 2: FlexColumnWidth(1)},
          children: [
            TableRow(
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.4)),
              children: [
                _cell(context, 'Category', bold: true),
                _cell(context, 'Amount', bold: true, right: true),
                _cell(context, '%', bold: true, right: true),
              ],
            ),
            for (final row in rows)
              TableRow(children: [
                _cell(context, row.key),
                _cell(context, fmtAmt(row.value), right: true),
                _cell(context, expense > 0 ? '${(row.value / expense * 100).toStringAsFixed(1)}%' : '0%', right: true),
              ]),
          ],
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, String text, {bool bold = false, bool right = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Text(text,
            textAlign: right ? TextAlign.right : TextAlign.left,
            style: TextStyle(fontSize: 11, fontWeight: bold ? FontWeight.bold : FontWeight.normal),
            overflow: TextOverflow.ellipsis),
      );

  // ── Category trend ──
  Widget _buildTrend(BuildContext context, List<Txn> transactions, int cy, int cm, String? resolvedTag) {
    final expenseTags = {for (final t in transactions)
          if (t.type == TransactionType.expense) t.tag}
        .toList()
      ..sort();
    if (expenseTags.isEmpty || resolvedTag == null) return const SizedBox.shrink();
    final tag = resolvedTag;

    final months = List.generate(12, (i) {
      var y = cy, m = cm - (11 - i);
      while (m <= 0) {
        m += 12;
        y -= 1;
      }
      return (y, m);
    });
    final totals = months.map((ym) {
      return transactions
          .where((t) => t.type == TransactionType.expense && t.tag == tag && t.dateTime.year == ym.$1 && t.dateTime.month == ym.$2)
          .fold(0.0, (s, t) => s + t.amount);
    }).toList();
    final maxY = totals.isEmpty ? 0.0 : totals.reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: expenseTags.take(8).map((tg) {
              final selected = tg == tag;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(tg, style: const TextStyle(fontSize: 11)),
                  selected: selected,
                  onSelected: (_) => setState(() => _trendTag = tg),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 140,
          child: maxY == 0
              ? Center(child: Text('No data available.', style: Theme.of(context).textTheme.labelSmall))
              : LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: maxY * 1.15,
                    gridData: const FlGridData(drawVerticalLine: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                            showTitles: true, reservedSize: 40, getTitlesWidget: (v, m) => Text(fmtAmt(v), style: const TextStyle(fontSize: 9))),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 2,
                          getTitlesWidget: (v, meta) {
                            final i = v.round();
                            if (i < 0 || i >= months.length) return const SizedBox.shrink();
                            return Text(kMonthAbbrev[months[i].$2 - 1], style: const TextStyle(fontSize: 9));
                          },
                        ),
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [for (var i = 0; i < totals.length; i++) FlSpot(i.toDouble(), totals[i])],
                        isCurved: true,
                        color: Theme.of(context).colorScheme.primary,
                        barWidth: 2.5,
                        dotData: const FlDotData(show: true),
                        belowBarData:
                            BarAreaData(show: true, color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  // ── Balance table ──
  Widget _buildBalanceTable(BuildContext context, List<Txn> transactions, int cy, int cm) {
    final allRows = List.generate(12, (i) {
      var y = cy, m = cm - (11 - i);
      while (m <= 0) {
        m += 12;
        y -= 1;
      }
      final inc = sumByType(
          transactions.where((t) => t.dateTime.year == y && t.dateTime.month == m).toList(), TransactionType.income);
      final exp = sumByType(
          transactions.where((t) => t.dateTime.year == y && t.dateTime.month == m).toList(), TransactionType.expense);
      return (label: monthLabel(y, m), income: inc, expense: exp, net: inc - exp);
    });
    final rows = allRows.where((r) => r.income > 0 || r.expense > 0).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    final skipped = allRows.length - rows.length;

    var carry = 0.0;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '"Cumulative" is a running total starting from the first month shown below — not your actual account balance.'
          '${skipped > 0 ? ' $skipped month${skipped != 1 ? 's' : ''} with no activity are hidden.' : ''}',
          style: Theme.of(context).textTheme.labelSmall,
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            border: TableBorder.all(color: scheme.outlineVariant, width: 0.5),
            defaultColumnWidth: const FixedColumnWidth(72),
            children: [
              TableRow(
                decoration: BoxDecoration(color: scheme.primary),
                children: [
                  for (final h in ['Month', 'Income', 'Expense', 'Net', 'Cumulative'])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      child:
                          Text(h, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                ],
              ),
              for (final r in rows)
                TableRow(children: [
                  _cell(context, r.label, bold: true),
                  _cell(context, fmtAmt(r.income), right: true),
                  _cell(context, fmtAmt(r.expense), right: true),
                  _cell(context, '${r.net < 0 ? '-' : ''}${fmtAmt(r.net)}', right: true),
                  Builder(builder: (context) {
                    carry += r.net;
                    return _cell(context, '${carry < 0 ? '-' : ''}${fmtAmt(carry)}', right: true);
                  }),
                ]),
            ],
          ),
        ),
      ],
    );
  }

  // ── PDF export / print ──
  Future<Uint8List> _buildReportPdfBytes(List<Txn> transactions, int cy, int cm) async {
      bool inMonth(Txn t, int y, int m) => t.dateTime.year == y && t.dateTime.month == m;
      final thisMonth = transactions.where((t) => inMonth(t, cy, cm)).toList();
      final income = sumByType(thisMonth, TransactionType.income);
      final expense = sumByType(thisMonth, TransactionType.expense);
      final net = income - expense;
      final savings = income > 0 ? net / income * 100 : null;
      final rows = _breakdownRows(thisMonth);

      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (context) => [
            pw.Header(level: 0, text: 'Monthly Report — ${monthLabel(cy, cm)}'),
            pw.Text('${thisMonth.length} transactions', style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 16),
            pw.Header(level: 1, text: 'Summary'),
            pw.TableHelper.fromTextArray(
              headers: ['Metric', 'Value'],
              data: [
                ['Income', fmtAmt(income)],
                ['Expense', fmtAmt(expense)],
                ['Net', '${net < 0 ? '-' : ''}${fmtAmt(net)}'],
                ['Savings rate', savings != null ? '${savings.toStringAsFixed(1)}%' : '-'],
              ],
            ),
            pw.SizedBox(height: 16),
            if (rows.isNotEmpty) ...[
              pw.Header(level: 1, text: 'Expense Breakdown'),
              pw.TableHelper.fromTextArray(
                headers: ['Category', 'Amount', '%'],
                data: [
                  for (final r in rows)
                    [
                      r.key,
                      fmtAmt(r.value),
                      expense > 0 ? '${(r.value / expense * 100).toStringAsFixed(1)}%' : '0%',
                    ],
                ],
              ),
              pw.SizedBox(height: 16),
            ],
            pw.Header(level: 1, text: 'Balance (12 months)'),
            pw.Builder(builder: (context) {
              final allRows = List.generate(12, (i) {
                var y = cy, m = cm - (11 - i);
                while (m <= 0) {
                  m += 12;
                  y -= 1;
                }
                final inc = sumByType(
                    transactions.where((t) => t.dateTime.year == y && t.dateTime.month == m).toList(),
                    TransactionType.income);
                final exp = sumByType(
                    transactions.where((t) => t.dateTime.year == y && t.dateTime.month == m).toList(),
                    TransactionType.expense);
                return (label: monthLabel(y, m), income: inc, expense: exp, net: inc - exp);
              }).where((r) => r.income > 0 || r.expense > 0).toList();
              var carry = 0.0;
              return pw.TableHelper.fromTextArray(
                headers: ['Month', 'Income', 'Expense', 'Net', 'Cumulative'],
                data: [
                  for (final r in allRows)
                    [
                      r.label,
                      fmtAmt(r.income),
                      fmtAmt(r.expense),
                      '${r.net < 0 ? '-' : ''}${fmtAmt(r.net)}',
                      () {
                        carry += r.net;
                        return '${carry < 0 ? '-' : ''}${fmtAmt(carry)}';
                      }(),
                    ],
                ],
              );
            }),
          ],
        ),
      );

      return doc.save();
  }

  Future<void> _export(List<Txn> transactions, int cy, int cm) async {
    setState(() => _exporting = true);
    try {
      final bytes = await _buildReportPdfBytes(transactions, cy, cm);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'report-$cy-${cm.toString().padLeft(2, '0')}.pdf',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _print(List<Txn> transactions, int cy, int cm) async {
    setState(() => _printing = true);
    try {
      final bytes = await _buildReportPdfBytes(transactions, cy, cm);
      await Printing.layoutPdf(
        onLayout: (format) async => bytes,
        name: 'report-$cy-${cm.toString().padLeft(2, '0')}.pdf',
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }
}
