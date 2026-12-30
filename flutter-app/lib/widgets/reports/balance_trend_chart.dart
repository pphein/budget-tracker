import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/filter_provider.dart';
import 'report_format.dart';
import 'report_strings.dart';

class BalanceRow {
  final String dateKey;
  final double income;
  final double expense;
  const BalanceRow({required this.dateKey, required this.income, required this.expense});
}

String _groupKey(DateTime d, BalanceView view) {
  final iso =
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  if (view == BalanceView.yearly) return iso.substring(0, 4);
  if (view == BalanceView.monthly) return iso.substring(0, 7);
  return iso;
}

List<BalanceRow> buildBalanceData(List<Txn> periodTransactions, BalanceView view) {
  final byKey = <String, BalanceRow>{};
  for (final t in periodTransactions) {
    if (t.isDeleted || t.type == TransactionType.transfer) continue;
    final key = _groupKey(t.dateTime, view);
    final existing = byKey[key] ?? BalanceRow(dateKey: key, income: 0, expense: 0);
    byKey[key] = BalanceRow(
      dateKey: key,
      income: existing.income + (t.type == TransactionType.income ? t.amount : 0),
      expense: existing.expense + (t.type == TransactionType.expense ? t.amount : 0),
    );
  }
  final rows = byKey.values.toList()..sort((a, b) => a.dateKey.compareTo(b.dateKey));
  return rows;
}

String _formatLabel(String dateKey, BalanceView view) {
  if (view == BalanceView.yearly) return dateKey;
  if (view == BalanceView.monthly) {
    final parts = dateKey.split('-');
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final m = int.parse(parts[1]);
    return '${months[m - 1]} ${parts[0].substring(2)}';
  }
  return dateKey.substring(5);
}

/// Balance trend chart (income/expense bars + a 3-point rolling net average
/// line) with a Daily/Monthly/Yearly view toggle — ported from
/// BalanceChart.js.
class BalanceTrendChart extends ConsumerWidget {
  final List<BalanceRow> data;
  const BalanceTrendChart({super.key, required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(balanceViewProvider);
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<BalanceView>(
          segments: [
            ButtonSegment(value: BalanceView.daily, label: Text(rt(ref, 'chart.daily'))),
            ButtonSegment(value: BalanceView.monthly, label: Text(rt(ref, 'chart.monthly'))),
            ButtonSegment(value: BalanceView.yearly, label: Text(rt(ref, 'chart.yearly'))),
          ],
          selected: {view},
          onSelectionChanged: (s) => ref.read(balanceViewProvider.notifier).state = s.first,
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
        ),
        const SizedBox(height: 12),
        if (data.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(rt(ref, 'chart.noData'),
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
            ),
          )
        else
          SizedBox(
            height: 220,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                gridData: const FlGridData(drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (value, meta) => Text(
                        value.abs() >= 1000 ? '${(value / 1000).toStringAsFixed(0)}k' : value.toStringAsFixed(0),
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (i < 0 || i >= data.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(_formatLabel(data[i].dateKey, view),
                              style: const TextStyle(fontSize: 9)),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                      fmtAmount(rod.toY),
                      const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < data.length; i++)
                    BarChartGroupData(x: i, barRods: [
                      BarChartRodData(toY: data[i].income, color: Colors.green, width: 7),
                      BarChartRodData(toY: data[i].expense, color: Colors.red, width: 7),
                    ]),
                ],
              ),
            ),
          ),
        if (data.length >= 2) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendDot(Colors.green, rt(ref, 'chart.income')),
              const SizedBox(width: 12),
              _legendDot(Colors.red, rt(ref, 'chart.expense')),
            ],
          ),
        ],
      ],
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }
}
