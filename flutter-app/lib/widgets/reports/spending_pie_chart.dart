import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/tag.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../utils/tag_colors.dart';
import 'report_format.dart';
import 'report_strings.dart';

/// Expense-by-tag donut + legend — ported from SpendingPieChart.js.
class SpendingPieChart extends ConsumerWidget {
  final List<Txn> periodTransactions;
  final List<Tag> allTags;
  final TransactionType type;

  const SpendingPieChart({
    super.key,
    required this.periodTransactions,
    required this.allTags,
    this.type = TransactionType.expense,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final byTag = <String, double>{};
    for (final t in periodTransactions) {
      if (t.isDeleted || t.type != type) continue;
      byTag[t.tag] = (byTag[t.tag] ?? 0) + t.amount;
    }
    final total = byTag.values.fold<double>(0, (s, v) => s + v);
    if (total <= 0) return const SizedBox.shrink();

    final entries = byTag.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final scheme = Theme.of(context).colorScheme;

    Color colorFor(String tagName, int index) {
      Tag? tag;
      for (final candidate in allTags) {
        if (candidate.name == tagName) {
          tag = candidate;
          break;
        }
      }
      return colorForTagIndex(tag?.colorIndex ?? index);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          type == TransactionType.expense ? rt(ref, 'breakdown.expense') : rt(ref, 'breakdown.income'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 32,
                  sections: [
                    for (var i = 0; i < entries.length; i++)
                      PieChartSectionData(
                        value: entries[i].value,
                        color: colorFor(entries[i].key, i),
                        showTitle: false,
                        radius: 24,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < entries.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                                color: colorFor(entries[i].key, i), shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              entries[i].key,
                              style: const TextStyle(fontSize: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            fmtPercent(entries[i].value / total * 100),
                            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
