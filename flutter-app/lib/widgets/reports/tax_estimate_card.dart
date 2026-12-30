import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../utils/tax_calculator.dart';
import 'insight_cards.dart';
import 'report_i18n.dart';
import 'report_utils.dart';

/// Monthly tax estimate card — equivalent to the original app's TaxCard.js.
/// `monthlyIncome` is the income total for whatever year/month filter the
/// user currently has selected (web's `periodTransactions`), annualized ×12
/// for the bracket calculation. Note the header label below intentionally
/// stays pinned to the real current month — that matches web, which computes
/// its header's `monthLabel` from `new Date()` regardless of the active
/// filter, even though the income figure itself is filter-scoped.
class TaxEstimateCard extends ConsumerStatefulWidget {
  final List<Txn> transactions;
  final String countryCode;
  final Set<int> filterYears;
  final Set<int> filterMonths;
  const TaxEstimateCard({
    super.key,
    required this.transactions,
    required this.countryCode,
    required this.filterYears,
    required this.filterMonths,
  });

  @override
  ConsumerState<TaxEstimateCard> createState() => _TaxEstimateCardState();
}

class _TaxEstimateCardState extends ConsumerState<TaxEstimateCard> {
  bool _showBreakdown = false;

  @override
  Widget build(BuildContext context) {
    final country = taxCountryByCode(widget.countryCode);
    final now = DateTime.now();
    final monthlyIncome = widget.transactions
        .where((t) => !t.isDeleted && t.type == TransactionType.income)
        .where((t) =>
            (widget.filterYears.isEmpty || widget.filterYears.contains(t.dateTime.year)) &&
            (widget.filterMonths.isEmpty || widget.filterMonths.contains(t.dateTime.month)))
        .fold(0.0, (s, t) => s + t.amount);

    final result = calculateTax(monthlyIncome * 12, widget.countryCode);
    final monthlyTax = result.tax / 12;
    final afterTax = monthlyIncome - monthlyTax;
    final scheme = Theme.of(context).colorScheme;

    return InsightCard(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Text(country.flag, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(rt(ref, 'taxEstimate'), style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('${country.name} · ${monthLabel(now.year, now.month)}',
                          style: Theme.of(context).textTheme.labelSmall, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _showBreakdown = !_showBreakdown),
            child: Text(_showBreakdown ? rt(ref, 'hide') : rt(ref, 'details')),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _summaryBox(context, rt(ref, 'income'), fmtAmt(monthlyIncome), scheme.onSurface,
                  scheme.surfaceContainerHighest.withValues(alpha: 0.4)),
              const SizedBox(width: 6),
              _summaryBox(context, rt(ref, 'estTax'), '−${fmtAmt(monthlyTax)}', Colors.red,
                  Colors.red.withValues(alpha: 0.08)),
              const SizedBox(width: 6),
              _summaryBox(context, rt(ref, 'afterTax'), fmtAmt(afterTax), Colors.green,
                  Colors.green.withValues(alpha: 0.08)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${rt(ref, 'effectiveRate')}: ${result.effectiveRate.toStringAsFixed(1)}%',
                  style: Theme.of(context).textTheme.labelSmall),
              Text('${rt(ref, 'annualEst')}: ${fmtAmt(result.tax)}', style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (result.effectiveRate * 2 / 100).clamp(0, 1),
              minHeight: 6,
              backgroundColor: scheme.surfaceContainerHighest,
              color: Colors.red.shade300,
            ),
          ),
          if (_showBreakdown) ...[
            const Divider(height: 24),
            Text(rt(ref, 'bracketBreakdown'),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (result.breakdown.isEmpty)
              Text(rt(ref, 'noTaxApplicable'), style: Theme.of(context).textTheme.labelSmall)
            else ...[
              for (final line in result.breakdown)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                          '${fmtAmt(line.min)}–${line.max != null ? fmtAmt(line.max!) : '∞'} @ ${line.rate}%',
                          style: const TextStyle(fontSize: 11)),
                      Text('−${fmtAmt(line.taxForBracket)}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.red)),
                    ],
                  ),
                ),
              const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(rt(ref, 'annualEst'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  Text(fmtAmt(result.tax), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
            ],
            const SizedBox(height: 6),
            Text(rt(ref, 'taxDisclaimer'), style: Theme.of(context).textTheme.labelSmall),
          ],
        ],
      ),
    );
  }

  Widget _summaryBox(BuildContext context, String label, String value, Color valueColor, Color bg) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
          child: Column(
            children: [
              Text(label, style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 2),
              Text(value,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: valueColor),
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      );
}
