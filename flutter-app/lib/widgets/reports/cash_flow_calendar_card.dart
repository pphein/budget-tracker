import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import 'insight_cards.dart';
import 'report_i18n.dart';
import 'report_utils.dart';

class _MonthKey {
  final int year;
  final int month;
  const _MonthKey(this.year, this.month);
  String get key => monthKeyOf(year, month);
  @override
  bool operator ==(Object other) => other is _MonthKey && other.year == year && other.month == month;
  @override
  int get hashCode => Object.hash(year, month);
}

/// Compact month-grid heatmap of daily net flow — equivalent to the original
/// app's CashFlowCalendar.js. Only renders when both year and month filters
/// have at least one selection (same gate as the original).
class CashFlowCalendarCard extends ConsumerStatefulWidget {
  final List<Txn> transactions;
  final Set<int> filterYears;
  final Set<int> filterMonths;
  const CashFlowCalendarCard({
    super.key,
    required this.transactions,
    required this.filterYears,
    required this.filterMonths,
  });

  @override
  ConsumerState<CashFlowCalendarCard> createState() => _CashFlowCalendarCardState();
}

class _CashFlowCalendarCardState extends ConsumerState<CashFlowCalendarCard> {
  _MonthKey? _active;

  List<_MonthKey> _combos() {
    if (widget.filterYears.isEmpty || widget.filterMonths.isEmpty) return const [];
    final combos = <_MonthKey>[];
    for (final y in widget.filterYears) {
      for (final m in widget.filterMonths) {
        combos.add(_MonthKey(y, m));
      }
    }
    combos.sort((a, b) => a.year != b.year ? a.year - b.year : a.month - b.month);
    return combos;
  }

  @override
  Widget build(BuildContext context) {
    final combos = _combos();
    if (combos.isEmpty) return const SizedBox.shrink();
    if (_active == null || !combos.contains(_active)) _active = combos.last;
    final active = _active!;

    return InsightCard(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          cardLabel(context, rt(ref, 'cashFlow')),
          if (combos.length > 1)
            DropdownButtonHideUnderline(
              child: DropdownButton<_MonthKey>(
                value: active,
                isDense: true,
                items: combos
                    .map((c) => DropdownMenuItem(
                          value: c,
                          child: Text(monthLabel(c.year, c.month), style: const TextStyle(fontSize: 12)),
                        ))
                    .toList(),
                onChanged: (v) => setState(() => _active = v),
              ),
            )
          else
            Text(monthLabel(active.year, active.month), style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
      child: _MonthCalendar(
        key: ValueKey(active.key),
        year: active.year,
        month: active.month,
        transactions: widget.transactions,
      ),
    );
  }
}

class _MonthCalendar extends ConsumerStatefulWidget {
  final int year;
  final int month;
  final List<Txn> transactions;
  const _MonthCalendar({super.key, required this.year, required this.month, required this.transactions});

  @override
  ConsumerState<_MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends ConsumerState<_MonthCalendar> {
  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(widget.year, widget.month + 1, 0).day;
    final firstDow = DateTime(widget.year, widget.month, 1).weekday % 7; // 0=Sun

    final dayMap = <int, (double, double, List<Txn>)>{};
    for (final t in widget.transactions) {
      if (t.isDeleted) continue;
      final d = t.dateTime;
      if (d.year != widget.year || d.month != widget.month) continue;
      final cur = dayMap[d.day] ?? (0.0, 0.0, <Txn>[]);
      final records = [...cur.$3, t];
      if (t.type == TransactionType.income) {
        dayMap[d.day] = (cur.$1 + t.amount, cur.$2, records);
      } else if (t.type == TransactionType.expense) {
        dayMap[d.day] = (cur.$1, cur.$2 + t.amount, records);
      } else {
        dayMap[d.day] = (cur.$1, cur.$2, records);
      }
    }

    final now = DateTime.now();
    bool isToday(int d) => now.year == widget.year && now.month == widget.month && now.day == d;

    Color cellColor(int? day) {
      final scheme = Theme.of(context).colorScheme;
      if (day == null) return Colors.transparent;
      final data = dayMap[day];
      if (data == null) return scheme.surfaceContainerHighest.withValues(alpha: 0.4);
      final net = data.$1 - data.$2;
      if (net > 0) return Colors.green.withValues(alpha: 0.22);
      if (net < 0) return Colors.red.withValues(alpha: 0.22);
      return scheme.surfaceContainerHighest;
    }

    Color cellTextColor(int? day) {
      if (day == null) return Colors.transparent;
      final data = dayMap[day];
      if (data == null) return Theme.of(context).colorScheme.onSurfaceVariant;
      final net = data.$1 - data.$2;
      if (net > 0) return Colors.green.shade700;
      if (net < 0) return Colors.red.shade700;
      return Theme.of(context).colorScheme.onSurface;
    }

    final cells = <int?>[for (var i = 0; i < firstDow; i++) null, for (var d = 1; d <= daysInMonth; d++) d];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 3,
          crossAxisSpacing: 3,
          children: [
            ...kDayAbbrev.map((d) => Center(
                  child: Text(d, style: Theme.of(context).textTheme.labelSmall),
                )),
            ...cells.map((day) {
              if (day == null) return const SizedBox.shrink();
              final today = isToday(day);
              return InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => _showDayDetail(context, day, dayMap[day]?.$3 ?? const []),
                child: Container(
                  decoration: BoxDecoration(
                    color: cellColor(day),
                    borderRadius: BorderRadius.circular(6),
                    border: today ? Border.all(color: Theme.of(context).colorScheme.primary, width: 1.5) : null,
                  ),
                  alignment: Alignment.center,
                  child: Text('$day',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: today ? FontWeight.bold : FontWeight.w500,
                          color: cellTextColor(day))),
                ),
              );
            }),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _legend(context, Colors.green.withValues(alpha: 0.4), rt(ref, 'netPositive')),
            _legend(context, Colors.red.withValues(alpha: 0.4), rt(ref, 'netNegative')),
            _legend(context, Theme.of(context).colorScheme.surfaceContainerHighest, rt(ref, 'noActivity')),
          ],
        ),
      ],
    );
  }

  Widget _legend(BuildContext context, Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 4),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      );

  void _showDayDetail(BuildContext context, int day, List<Txn> records) {
    final income = sumByType(records, TransactionType.income);
    final expense = sumByType(records, TransactionType.expense);
    final dateLabel = '${kDayAbbrev[DateTime(widget.year, widget.month, day).weekday % 7]} '
        '${kMonthAbbrev[widget.month - 1]} $day, ${widget.year}';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(dateLabel, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              if (records.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(rt(ref, 'noTransactionsThisDay'),
                        style: Theme.of(context).textTheme.bodyMedium),
                  ),
                )
              else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _statCol(context, rt(ref, 'income'), income, Colors.green),
                    _statCol(context, rt(ref, 'expense'), expense, Colors.red),
                    _statCol(context, rt(ref, 'net'), income - expense,
                        income - expense >= 0 ? Colors.green : Colors.red),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: records.length,
                    itemBuilder: (context, i) {
                      final t = records[i];
                      final isIncome = t.type == TransactionType.income;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(child: Text(t.tag)),
                            Text(
                              '${isIncome ? '+' : '-'}${fmtAmt(t.amount)}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: isIncome ? Colors.green : Colors.red),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _statCol(BuildContext context, String label, double value, Color color) => Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          Text(fmtAmt(value), style: TextStyle(fontWeight: FontWeight.w600, color: color)),
        ],
      );
}
