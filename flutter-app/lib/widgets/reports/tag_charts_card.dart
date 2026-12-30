import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/tag.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../utils/tag_colors.dart';
import 'insight_cards.dart';
import 'report_utils.dart';

/// 12-month expense trend line for one selected category — equivalent to
/// the original app's TagTrendChart.js.
class TagTrendChartCard extends ConsumerStatefulWidget {
  final List<Txn> transactions;
  final List<Tag> tags;
  const TagTrendChartCard({super.key, required this.transactions, required this.tags});

  @override
  ConsumerState<TagTrendChartCard> createState() => _TagTrendChartCardState();
}

class _TagTrendChartCardState extends ConsumerState<TagTrendChartCard> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final expenseTags = widget.tags.where((t) => t.type == TransactionType.expense).toList();
    if (expenseTags.isEmpty) return const SizedBox.shrink();
    final tag = _selected ?? expenseTags.first.name;

    final now = DateTime.now();
    final months = List.generate(12, (i) => DateTime(now.year, now.month - 11 + i, 1));
    final totals = months.map((m) {
      return widget.transactions
          .where((t) => !t.isDeleted && t.type == TransactionType.expense && t.tag == tag)
          .where((t) => t.dateTime.year == m.year && t.dateTime.month == m.month)
          .fold(0.0, (s, t) => s + t.amount);
    }).toList();

    final scheme = Theme.of(context).colorScheme;
    final maxY = (totals.isEmpty ? 0.0 : totals.reduce((a, b) => a > b ? a : b));

    return InsightCard(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text('Category Trend (12 months)',
                style: TextStyle(fontWeight: FontWeight.w600, color: scheme.primary), overflow: TextOverflow.ellipsis),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: tag,
              isDense: true,
              items: expenseTags
                  .map((t) => DropdownMenuItem(
                        value: t.name,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                                width: 7,
                                height: 7,
                                decoration:
                                    BoxDecoration(color: colorForTagIndex(t.colorIndex), shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 90),
                              child: Text(t.name, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                            ),
                          ],
                        ),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _selected = v),
            ),
          ),
        ],
      ),
      child: SizedBox(
        height: 150,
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
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (v, meta) =>
                            Text(fmtCompact(v), style: const TextStyle(fontSize: 9)),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 2,
                        getTitlesWidget: (v, meta) {
                          final i = v.round();
                          if (i < 0 || i >= months.length) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(kMonthAbbrev[months[i].month - 1],
                                style: const TextStyle(fontSize: 9)),
                          );
                        },
                      ),
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (spots) => spots
                          .map((s) => LineTooltipItem(fmtAmt(s.y), const TextStyle(fontSize: 11, color: Colors.white)))
                          .toList(),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [for (var i = 0; i < totals.length; i++) FlSpot(i.toDouble(), totals[i])],
                      isCurved: true,
                      color: scheme.primary,
                      barWidth: 2.5,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(show: true, color: scheme.primary.withValues(alpha: 0.12)),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Category × month expense heatmap (top 8 categories) — equivalent to the
/// original app's TagExpenseHeatmap.js.
class TagExpenseHeatmapCard extends ConsumerWidget {
  final List<Txn> transactions;
  final Set<int> filterYears;
  const TagExpenseHeatmapCard({super.key, required this.transactions, required this.filterYears});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    List<String> monthKeys;
    if (filterYears.length == 1) {
      final y = filterYears.first;
      final maxM = y == now.year ? now.month : 12;
      monthKeys = [for (var m = 1; m <= maxM; m++) monthKeyOf(y, m)];
    } else {
      monthKeys = pastMonthKeys(6);
    }

    final matrix = <String, Map<String, double>>{};
    final tagTotals = <String, double>{};
    for (final t in transactions) {
      if (t.isDeleted || t.type != TransactionType.expense) continue;
      final key = monthKeyOf(t.dateTime.year, t.dateTime.month);
      if (!monthKeys.contains(key)) continue;
      matrix.putIfAbsent(t.tag, () => {});
      matrix[t.tag]![key] = (matrix[t.tag]![key] ?? 0) + t.amount;
      tagTotals[t.tag] = (tagTotals[t.tag] ?? 0) + t.amount;
    }

    final tags = (tagTotals.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
        .take(8)
        .map((e) => e.key)
        .toList();
    if (tags.isEmpty) return const SizedBox.shrink();

    var maxVal = 0.0;
    for (final tag in tags) {
      for (final mk in monthKeys) {
        final v = matrix[tag]?[mk] ?? 0;
        if (v > maxVal) maxVal = v;
      }
    }

    String fmtMonthLabel(String key) => kMonthAbbrev[int.parse(key.split('-')[1]) - 1];

    return InsightCard(
      padding: const EdgeInsets.all(10),
      title: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: cardLabel(context, 'Expense Heatmap by Category'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const FixedColumnWidth(38),
              children: [
                TableRow(children: [
                  const SizedBox(width: 72),
                  for (final mk in monthKeys)
                    Center(child: Text(fmtMonthLabel(mk), style: Theme.of(context).textTheme.labelSmall)),
                ]),
                for (final tag in tags)
                  TableRow(children: [
                    SizedBox(
                      width: 72,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(tag, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    for (final mk in monthKeys)
                      Padding(
                        padding: const EdgeInsets.all(2),
                        child: _heatCell(context, matrix[tag]?[mk] ?? 0, maxVal),
                      ),
                  ]),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Low', style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(width: 6),
                Row(
                  children: [
                    for (final a in [0.12, 0.3, 0.5, 0.7, 0.85])
                      Container(
                        width: 18,
                        height: 10,
                        margin: const EdgeInsets.only(right: 2),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: a),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 6),
                Text('High', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heatCell(BuildContext context, double val, double maxVal) {
    final alpha = (maxVal > 0 && val > 0) ? (val / maxVal).clamp(0.12, 1.0) : 0.0;
    return Container(
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: alpha > 0 ? Colors.red.withValues(alpha: alpha * 0.85) : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
      ),
      child: val > 0
          ? Text(
              val >= 1000 ? '${(val / 1000).toStringAsFixed(0)}k' : val.round().toString(),
              style: TextStyle(
                  fontSize: 9, fontWeight: FontWeight.w600, color: alpha > 0.45 ? Colors.white : Colors.red.shade800),
            )
          : Text('·', style: TextStyle(color: Theme.of(context).colorScheme.outlineVariant)),
    );
  }
}
