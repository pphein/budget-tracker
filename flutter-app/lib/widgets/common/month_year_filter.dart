import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/filter_provider.dart';

const List<String> _monthAbbrev = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

/// Collapsible global Year+Month multi-select filter pill — equivalent to
/// the inline filter panel in the original App.js (and the standalone
/// MonthMultiPicker.js/YearMultiPicker.js).
class MonthYearFilterBar extends ConsumerStatefulWidget {
  const MonthYearFilterBar({super.key});

  @override
  ConsumerState<MonthYearFilterBar> createState() => _MonthYearFilterBarState();
}

class _MonthYearFilterBarState extends ConsumerState<MonthYearFilterBar> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final years = ref.watch(filterYearsProvider);
    final months = ref.watch(filterMonthsProvider);
    final nowYear = DateTime.now().year;
    final yearOptions = List.generate(8, (i) => nowYear - 6 + i);

    final sortedMonths = months.toList()..sort();
    final mLabel = months.isEmpty
        ? 'All months'
        : months.length <= 3
            ? sortedMonths.map((m) => _monthAbbrev[m - 1]).join(', ')
            : '${months.length} months';
    final yLabel = years.isEmpty ? 'All years' : (years.toList()..sort()).join(', ');
    final summary = '$mLabel · $yLabel';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month_outlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(summary)),
                  Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
            if (_expanded) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('YEAR',
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.5)),
                  if (years.isNotEmpty)
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => ref.read(filterYearsProvider.notifier).state = {},
                      child: const Text('Clear'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: yearOptions.map((y) {
                  final selected = years.contains(y);
                  return FilterChip(
                    label: Text('$y'),
                    selected: selected,
                    onSelected: (v) {
                      final next = {...years};
                      v ? next.add(y) : next.remove(y);
                      ref.read(filterYearsProvider.notifier).state = next;
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('MONTH',
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.5)),
                  if (months.isNotEmpty)
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => ref.read(filterMonthsProvider.notifier).state = {},
                      child: const Text('Clear'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List.generate(12, (i) => i + 1).map((m) {
                  final selected = months.contains(m);
                  return FilterChip(
                    label: Text(_monthAbbrev[m - 1]),
                    selected: selected,
                    onSelected: (v) {
                      final next = {...months};
                      v ? next.add(m) : next.remove(m);
                      ref.read(filterMonthsProvider.notifier).state = next;
                    },
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
