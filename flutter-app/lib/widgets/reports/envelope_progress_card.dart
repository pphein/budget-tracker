import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../utils/envelopes.dart';
import 'report_format.dart';
import 'report_strings.dart';

/// Envelope-budgeting progress (roll-forward allocation vs. spend per tag)
/// — ported from EnvelopeProgress.js.
class EnvelopeProgressCard extends ConsumerWidget {
  final Map<String, EnvelopeBalance> balances;

  const EnvelopeProgressCard({super.key, required this.balances});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = balances.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    if (entries.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rt(ref, 'envelope.title'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            for (final e in entries) ...[
              _envelopeRow(context, ref, e.key, e.value),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }

  Widget _envelopeRow(BuildContext context, WidgetRef ref, String tag, EnvelopeBalance b) {
    final pct = b.allocation > 0
        ? (b.spent / b.allocation * 100).clamp(0, 100).toDouble()
        : (b.spent > 0 ? 100.0 : 0.0);
    final over = b.available < 0;
    final warn = !over && b.allocation > 0 && pct >= 80;
    final color = over ? Colors.red : (warn ? Colors.orange : Colors.green);
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(tag, style: const TextStyle(fontSize: 13)),
            Text(
              '${fmtAmount(b.available)} ${rt(ref, 'envelope.available')}${over ? ' ${rt(ref, 'envelope.over')}' : ''}',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: pct / 100,
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}
