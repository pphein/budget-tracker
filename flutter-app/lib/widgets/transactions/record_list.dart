import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../i18n/t.dart';
import '../../models/tag.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/filter_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../screens/qr/qr_share_screen.dart';
import '../../screens/qr/qr_strings.dart';
import '../../screens/transactions/edit_transaction_screen.dart';
import '../../utils/csv_export.dart';
import '../../utils/qr_share.dart';
import '../../utils/tag_colors.dart';
import '../common/confirm_dialog.dart';
import '../common/skeleton_rows.dart';
import '../common/toast.dart';
import 'filter_bar.dart';
import 'txn_strings.dart';

final _fmt = NumberFormat.decimalPattern();
final _dateFmt = DateFormat('dd MMM yyyy');

enum _SortKey { tag, amount, date }

/// Sorted transaction list with running balance, search + tag filter,
/// sortable columns, anomaly-amount flagging, bulk-select + QR share,
/// CSV export, swipe-to-edit/delete, and a tap-to-open detail sheet —
/// equivalent to the original app's RecordList.js + Filter.js.
class TransactionRecordList extends ConsumerStatefulWidget {
  final TransactionType type;
  const TransactionRecordList({super.key, required this.type});

  @override
  ConsumerState<TransactionRecordList> createState() => _TransactionRecordListState();
}

class _TransactionRecordListState extends ConsumerState<TransactionRecordList> {
  _SortKey _sortKey = _SortKey.date;
  bool _sortAsc = false;
  bool _selectMode = false;
  final Set<int> _selectedIds = {};

  void _toggleSort(_SortKey key) {
    setState(() {
      if (_sortKey == key) {
        _sortAsc = !_sortAsc;
      } else {
        _sortKey = key;
        _sortAsc = true;
      }
    });
  }

  void _toggleSelected(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _exitSelectMode() {
    setState(() {
      _selectMode = false;
      _selectedIds.clear();
    });
  }

  // Anomaly detection — flags records > mean + 2σ per tag (needs ≥ 3 records
  // per tag) — ported 1:1 from web's RecordList.js.
  Set<int> _computeAnomalyIds(List<Txn> sorted) {
    final byTag = <String, List<Txn>>{};
    for (final t in sorted) {
      byTag.putIfAbsent(t.tag, () => []).add(t);
    }
    final ids = <int>{};
    for (final items in byTag.values) {
      if (items.length < 3) continue;
      final amounts = items.map((t) => t.amount).toList();
      final mean = amounts.reduce((a, b) => a + b) / amounts.length;
      final variance = amounts.map((a) => pow(a - mean, 2)).reduce((a, b) => a + b) / amounts.length;
      final std = sqrt(variance);
      for (final t in items) {
        if (t.amount > mean + 2 * std && t.amount > mean * 2 && t.id != null) {
          ids.add(t.id!);
        }
      }
    }
    return ids;
  }

  Future<void> _exportCsv(List<Txn> rows) async {
    final csv = buildCsv(
      ['Category', 'Amount', 'Date', 'Note'],
      rows.map((r) => [r.tag, r.amount, r.date, r.notes]).toList(),
    );
    final dateStr = DateTime.now().toIso8601String().substring(0, 10);
    await shareCsv(csv, '${widget.type.value}_records_$dateStr.csv');
  }

  Future<void> _shareSelected(List<Txn> selected) async {
    final payload = buildTxnPayload(selected);
    _exitSelectMode();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QrShareScreen(
          payload: payload,
          title: qt(ref, 'share.txnsTitle'),
          description: qt(ref, 'share.txnsDesc'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final txnsAsync = ref.watch(transactionsProvider);
    final tagsAsync = ref.watch(tagsProvider);
    final featureFlags = ref.watch(featureFlagsProvider).valueOrNull;
    final years = ref.watch(filterYearsProvider);
    final months = ref.watch(filterMonthsProvider);
    final search = ref.watch(searchQueryProvider);
    final tagFilter = ref.watch(tagFilterProvider);

    final allTags = tagsAsync.valueOrNull ?? <Tag>[];
    final typeTags = allTags.where((tg) => tg.type == widget.type).toList();

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: txnsAsync.when(
          loading: () => const SkeletonRows(),
          error: (e, st) => Text('Error: $e'),
          data: (all) {
            final period = all.where((t) {
              if (t.isDeleted) return false;
              final d = t.dateTime;
              if (years.isNotEmpty && !years.contains(d.year)) return false;
              if (months.isNotEmpty && !months.contains(d.month)) return false;
              return true;
            });

            final filtered = period.where((t) {
              if (t.type != widget.type) return false;
              if (tagFilter.isNotEmpty && !tagFilter.contains(t.tag)) return false;
              if (search.trim().isNotEmpty) {
                final q = search.trim().toLowerCase();
                if (!t.tag.toLowerCase().contains(q) && !t.notes.toLowerCase().contains(q)) {
                  return false;
                }
              }
              return true;
            }).toList();

            final ascendingByDate = [...filtered]..sort((a, b) => a.date.compareTo(b.date));
            final runningById = <int, double>{};
            var running = 0.0;
            for (final t in ascendingByDate) {
              running += t.amount;
              if (t.id != null) runningById[t.id!] = running;
            }

            final sorted = [...filtered]..sort((a, b) {
                int cmp;
                switch (_sortKey) {
                  case _SortKey.tag:
                    cmp = a.tag.compareTo(b.tag);
                  case _SortKey.amount:
                    cmp = a.amount.compareTo(b.amount);
                  case _SortKey.date:
                    cmp = a.date.compareTo(b.date);
                }
                return _sortAsc ? cmp : -cmp;
              });
            final total = sorted.fold<double>(0, (s, t) => s + t.amount);
            final anomalyIds = _computeAnomalyIds(sorted);

            final selectedRecords = sorted.where((t) => t.id != null && _selectedIds.contains(t.id)).toList();
            final sharePayload = selectedRecords.isNotEmpty ? buildTxnPayload(selectedRecords) : null;
            final shareJson = sharePayload != null ? encodePayload(sharePayload) : null;
            final shareTooLarge = sharePayload != null && !fitsInQr(sharePayload);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TransactionFilterBar(
                  tags: typeTags,
                  showSearch: featureFlags?.search ?? true,
                  showTagFilter: featureFlags?.tagFilter ?? true,
                ),
                const SizedBox(height: 4),
                if (sorted.isEmpty)
                  _EmptyState(type: widget.type)
                else ...[
                  _SortHeaderRow(
                    sortKey: _sortKey,
                    sortAsc: _sortAsc,
                    onSort: _toggleSort,
                  ),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: sorted.length,
                    separatorBuilder: (context, i) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final t = sorted[i];
                      final match = typeTags.where((tg) => tg.name == t.tag);
                      final tagColor = match.isNotEmpty ? colorForTagIndex(match.first.colorIndex) : null;
                      return _RecordRow(
                        txn: t,
                        color: tagColor,
                        running: t.id != null ? runningById[t.id!] : null,
                        featureReconciliation: featureFlags?.reconciliation ?? false,
                        isAnomaly: t.id != null && anomalyIds.contains(t.id),
                        selectMode: _selectMode,
                        selected: t.id != null && _selectedIds.contains(t.id),
                        onToggleSelected: () => t.id != null ? _toggleSelected(t.id!) : null,
                      );
                    },
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(tt(ref, 'txn.total'), style: theme.textTheme.titleSmall),
                      Text(_fmt.format(total),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () => _exportCsv(sorted),
                        icon: const Icon(Icons.file_download_outlined, size: 16),
                        label: Text(tt(ref, 'txn.export')),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => setState(() {
                          if (_selectMode) {
                            _exitSelectMode();
                          } else {
                            _selectMode = true;
                          }
                        }),
                        child: Text(_selectMode ? tt(ref, 'txn.cancel') : tt(ref, 'txn.select')),
                      ),
                    ],
                  ),
                  if (_selectMode && selectedRecords.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(tt(ref, 'txn.selectedCount', n: selectedRecords.length),
                                  style: theme.textTheme.bodySmall),
                              Text(
                                '~${shareJson != null ? shareJson.length : 0} / $kQrMaxBytes bytes'
                                '${shareTooLarge ? tt(ref, 'txn.deselectSome') : ''}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: shareTooLarge ? theme.colorScheme.error : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _exitSelectMode,
                                  child: Text(t(ref, 'common.done')),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  onPressed: shareTooLarge ? null : () => _shareSelected(selectedRecords),
                                  child: Text(tt(ref, 'txn.shareViaQr')),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SortHeaderRow extends StatelessWidget {
  final _SortKey sortKey;
  final bool sortAsc;
  final ValueChanged<_SortKey> onSort;
  const _SortHeaderRow({required this.sortKey, required this.sortAsc, required this.onSort});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(flex: 3, child: _sortLabel(context, 'Category', _SortKey.tag)),
          Expanded(flex: 2, child: _sortLabel(context, 'Amount', _SortKey.amount, alignRight: true)),
          Expanded(flex: 2, child: _sortLabel(context, 'Date', _SortKey.date, alignRight: true)),
        ],
      ),
    );
  }

  Widget _sortLabel(BuildContext context, String label, _SortKey key, {bool alignRight = false}) {
    final active = sortKey == key;
    final theme = Theme.of(context);
    final color = active ? theme.colorScheme.primary : theme.colorScheme.outline;
    return InkWell(
      onTap: () => onSort(key),
      child: Row(
        mainAxisAlignment: alignRight ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
          Icon(
            !active
                ? Icons.unfold_more
                : (sortAsc ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down),
            size: 14,
            color: color,
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends ConsumerWidget {
  final TransactionType type;
  const _EmptyState({required this.type});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(Icons.payments_outlined, size: 48, color: theme.colorScheme.outlineVariant),
          const SizedBox(height: 12),
          Text(
            type == TransactionType.income
                ? tt(ref, 'txn.noRecordsIncome')
                : tt(ref, 'txn.noRecordsExpense'),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(tt(ref, 'txn.noRecordsHint'),
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
        ],
      ),
    );
  }
}

class _RecordRow extends ConsumerWidget {
  final Txn txn;
  final Color? color;
  final double? running;
  final bool featureReconciliation;
  final bool isAnomaly;
  final bool selectMode;
  final bool selected;
  final VoidCallback? onToggleSelected;
  const _RecordRow({
    required this.txn,
    required this.color,
    required this.running,
    required this.featureReconciliation,
    required this.isAnomaly,
    required this.selectMode,
    required this.selected,
    required this.onToggleSelected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    final row = ListTile(
      contentPadding: EdgeInsets.zero,
      tileColor: isAnomaly ? Colors.amber.withValues(alpha: 0.08) : null,
      onTap: () => selectMode ? onToggleSelected?.call() : _openDetailSheet(context, ref),
      leading: selectMode
          ? Checkbox(value: selected, onChanged: (_) => onToggleSelected?.call())
          : CircleAvatar(
              radius: 14,
              backgroundColor: color ?? theme.colorScheme.surfaceContainerHighest,
              child: featureReconciliation && txn.cleared
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
      title: Row(
        children: [
          if (isAnomaly) ...[
            Tooltip(
              message: tt(ref, 'txn.unusualAmount'),
              child: Icon(Icons.warning_amber_rounded, size: 14, color: Colors.amber.shade700),
            ),
            const SizedBox(width: 4),
          ],
          Flexible(child: Text(txn.tag, overflow: TextOverflow.ellipsis)),
        ],
      ),
      subtitle: Text(
        txn.notes.isEmpty ? _dateFmt.format(txn.dateTime) : '${_dateFmt.format(txn.dateTime)} · ${txn.notes}',
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(_fmt.format(txn.amount),
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          if (running != null)
            Text(_fmt.format(running),
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline)),
        ],
      ),
    );

    if (selectMode) return row;

    // Swipe left = delete flow, swipe right = edit — matches web's
    // RecordList.js onTouchStart/onTouchEnd swipe handling. `confirmDismiss`
    // always returns false (never actually removes the tile) because both
    // actions are modal/async — the delete confirm dialog or the edit
    // screen owns dismissing it, not the swipe gesture itself.
    return Dismissible(
      key: ValueKey(txn.id ?? txn.hashCode),
      direction: DismissDirection.horizontal,
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          await _handleDelete(context, ref);
        } else if (context.mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => EditTransactionScreen(txn: txn)),
          );
        }
        return false;
      },
      background: Container(
        color: theme.colorScheme.errorContainer,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 16),
        child: Icon(Icons.delete_outline, color: theme.colorScheme.onErrorContainer),
      ),
      secondaryBackground: Container(
        color: theme.colorScheme.primaryContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: Icon(Icons.edit_outlined, color: theme.colorScheme.onPrimaryContainer),
      ),
      child: row,
    );
  }

  Future<void> _handleDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context,
      title: t(ref, 'deleteConfirm.title'),
      message: _deleteSummary,
      danger: true,
      confirmLabel: t(ref, 'common.delete'),
      cancelLabel: t(ref, 'common.cancel'),
    );
    if (confirmed && txn.id != null && context.mounted) {
      await ref.read(transactionsProvider.notifier).softDelete(txn.id!);
      if (context.mounted) showToast(context, tt(ref, 'txn.deleted'));
    }
  }

  void _openDetailSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Theme.of(sheetContext).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              if (isAnomaly)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, size: 16, color: Colors.amber.shade700),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(tt(ref, 'txn.unusualCategory'),
                            style: TextStyle(fontSize: 12, color: Colors.amber.shade900)),
                      ),
                    ],
                  ),
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: color ?? Theme.of(sheetContext).colorScheme.surfaceContainerHighest,
                ),
                title: Text(txn.tag),
                subtitle: Text(_dateFmt.format(txn.dateTime)),
                trailing: Text(_fmt.format(txn.amount),
                    style: Theme.of(sheetContext).textTheme.titleMedium),
              ),
              if (txn.notes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(txn.notes, style: Theme.of(sheetContext).textTheme.bodyMedium),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => EditTransactionScreen(txn: txn)),
                        );
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(tt(ref, 'txn.edit')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (featureReconciliation)
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.teal),
                        onPressed: () async {
                          await ref
                              .read(transactionsProvider.notifier)
                              .setCleared(txn.id!, !txn.cleared);
                          if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                        },
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: Text(txn.cleared ? tt(ref, 'txn.markPending') : tt(ref, 'txn.markCleared')),
                      ),
                    ),
                  if (featureReconciliation) const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(sheetContext).colorScheme.error,
                        foregroundColor: Theme.of(sheetContext).colorScheme.onError,
                      ),
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        await _handleDelete(context, ref);
                      },
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: Text(tt(ref, 'txn.delete')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _deleteSummary =>
      '${txn.tag} — ${_fmt.format(txn.amount)} — ${_dateFmt.format(txn.dateTime)}';
}
