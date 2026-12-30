import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../i18n/t.dart';
import '../../models/transaction.dart';
import '../../providers/transactions_provider.dart';
import '../../widgets/common/skeleton_rows.dart';

final _amountFmt = NumberFormat.decimalPattern();
final _dateFmt = DateFormat.yMMMd();

/// Browses soft-deleted transactions — restore or permanently delete.
/// Mirrors the original app's TrashModal.js; items purge automatically
/// ~30 days after deletion (see trash.retention).
class TrashScreen extends ConsumerWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trashed = ref.watch(trashedTransactionsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t(ref, 'trash.title'))),
      body: SafeArea(
        child: trashed.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: SkeletonRows(),
          ),
          error: (e, _) => Center(child: Text('$e')),
          data: (items) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(
                  t(ref, 'trash.retention'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          t(ref, 'trash.empty'),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.outline,
                              ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) => _TrashRow(txn: items[i]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrashRow extends ConsumerStatefulWidget {
  final Txn txn;
  const _TrashRow({required this.txn});

  @override
  ConsumerState<_TrashRow> createState() => _TrashRowState();
}

// Matches web's inline two-tap pattern (TrashModal.js's `confirmingId` state)
// instead of a separate confirm dialog: first tap arms the button (fills red),
// second tap on the same button actually purges.
class _TrashRowState extends ConsumerState<_TrashRow> {
  bool _armed = false;

  @override
  Widget build(BuildContext context) {
    final txn = widget.txn;
    final theme = Theme.of(context);
    DateTime? date;
    try {
      date = DateTime.parse(txn.date);
    } catch (_) {
      date = null;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(txn.tag, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  '${_amountFmt.format(txn.amount)} MMK${date != null ? ' · ${_dateFmt.format(date)}' : ''}',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: t(ref, 'trash.restore'),
            icon: Icon(Icons.restore, color: theme.colorScheme.primary),
            onPressed: () => ref.read(transactionsProvider.notifier).restore(txn.id!),
          ),
          IconButton(
            tooltip: t(ref, 'trash.deleteForever'),
            style: _armed
                ? IconButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                  )
                : null,
            icon: Icon(Icons.delete_forever_outlined,
                color: _armed ? theme.colorScheme.onError : theme.colorScheme.error),
            onPressed: () {
              if (_armed) {
                ref.read(transactionsProvider.notifier).permanentlyDelete(txn.id!);
              } else {
                setState(() => _armed = true);
              }
            },
          ),
        ],
      ),
    );
  }
}
