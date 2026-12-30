import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../i18n/t.dart';
import '../../models/debt.dart';
import '../../providers/debts_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common/toast.dart';

/// Small local strings map for text not already present in lib/i18n/strings.dart
/// (that file is owned by another concurrently-edited batch, so new keys live
/// here instead). Same terse tone / shape as strings.dart's `tr()`.
const Map<String, Map<String, String>> _strings = {
  'en': {
    'dueDate': 'Due date',
    'noDueDate': 'No due date',
    'logPaymentTitle': 'Log Payment',
    'paymentAmount': 'Payment amount',
    'remainingOf': 'remaining of',
    'percentPaid': 'paid',
    'interestSuffix': 'interest',
    'paymentLogged': 'Payment logged',
    'invalidAmount': 'Enter a valid amount',
    'nameRequired': 'Enter a name and principal amount',
  },
  'my': {
    'dueDate': 'ပေးဆပ်ရမည့်ရက်',
    'noDueDate': 'သတ်မှတ်ရက် မရှိပါ',
    'logPaymentTitle': 'ငွေပေးချေမှု မှတ်တမ်းတင်မည်',
    'paymentAmount': 'ပေးချေငွေပမာណ',
    'remainingOf': 'ကျန်ရှိ -',
    'percentPaid': 'ပေးဆပ်ပြီး',
    'interestSuffix': 'အတိုး',
    'paymentLogged': 'ငွေပေးချေမှု မှတ်တမ်းတင်ပြီးပါပြီ',
    'invalidAmount': 'မှန်ကန်သော ပမာဏ ထည့်ပါ',
    'nameRequired': 'အမည်နှင့် ငွေရင်းပမာဏ ထည့်ပါ',
  },
};

String _ls(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _strings[lang]?[key] ?? _strings['en']![key]!;
}

final _fmt = NumberFormat.decimalPattern();
String _money(double n) => _fmt.format(n.round());

class DebtsScreen extends ConsumerWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debtsAsync = ref.watch(debtsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t(ref, 'debts.title'))),
      body: debtsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (debts) {
          if (debts.isEmpty) {
            return Center(
              child: Text(
                t(ref, 'debts.none'),
                style: TextStyle(color: Theme.of(context).colorScheme.outline),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: debts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _DebtCard(debt: debts[i]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddDebtSheet(context, ref),
        icon: const Icon(Icons.add),
        label: Text(t(ref, 'debts.addDebt')),
      ),
    );
  }

  void _openAddDebtSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _AddDebtSheet(),
    );
  }
}

class _DebtCard extends ConsumerWidget {
  final Debt debt;
  const _DebtCard({required this.debt});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final paid = debt.paidAmount.clamp(0, debt.principal);
    final remaining = debt.remaining;
    final pct = debt.principal > 0 ? (paid / debt.principal * 100) : 0.0;
    final done = debt.isPaidOff;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (done)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(Icons.check_circle, size: 18, color: scheme.tertiary),
                  ),
                Expanded(
                  child: Text(
                    debt.name,
                    style: Theme.of(context).textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.payments_outlined),
                  tooltip: t(ref, 'debts.logPayment'),
                  visualDensity: VisualDensity.compact,
                  onPressed: done ? null : () => _logPayment(context, ref),
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline, color: scheme.error),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _delete(context, ref),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${_money(remaining)} ${_ls(ref, 'remainingOf')} ${_money(debt.principal)} MMK',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.outline),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (pct / 100).clamp(0, 1).toDouble(),
                minHeight: 6,
                backgroundColor: scheme.surfaceContainerHighest,
                color: done ? scheme.tertiary : scheme.error,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${pct.toStringAsFixed(1)}% ${_ls(ref, 'percentPaid')}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.outline),
                ),
                if (debt.interestRate != null)
                  Text(
                    '${debt.interestRate}% ${_ls(ref, 'interestSuffix')}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.outline),
                  ),
              ],
            ),
            if (debt.dueDate != null) ...[
              const SizedBox(height: 2),
              Text(
                '${_ls(ref, 'dueDate')}: ${_formatDate(debt.dueDate!)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.outline),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    return DateFormat.yMMMd().format(d);
  }

  Future<void> _logPayment(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_ls(ref, 'logPaymentTitle')),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: _ls(ref, 'paymentAmount')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(t(ref, 'common.cancel')),
          ),
          FilledButton(
            onPressed: () {
              final amt = double.tryParse(controller.text);
              Navigator.of(dialogContext).pop(amt);
            },
            child: Text(t(ref, 'debts.logPayment')),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    if (amount == null || amount <= 0) {
      if (amount != null) showToast(context, _ls(ref, 'invalidAmount'), isError: true);
      return;
    }
    await ref.read(debtsProvider.notifier).logPayment(debt.id!, amount);
    if (!context.mounted) return;
    showToast(context, _ls(ref, 'paymentLogged'));
  }

  // Web deletes immediately on tap, no confirm/toast (App.js's handleDeleteDebt).
  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    await ref.read(debtsProvider.notifier).delete(debt.id!);
  }
}

class _AddDebtSheet extends ConsumerStatefulWidget {
  const _AddDebtSheet();

  @override
  ConsumerState<_AddDebtSheet> createState() => _AddDebtSheetState();
}

class _AddDebtSheetState extends ConsumerState<_AddDebtSheet> {
  final _nameController = TextEditingController();
  final _principalController = TextEditingController();
  final _rateController = TextEditingController();
  DateTime? _dueDate;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _principalController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 20),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final principal = double.tryParse(_principalController.text.trim());
    if (name.isEmpty || principal == null || principal <= 0) {
      showToast(context, _ls(ref, 'nameRequired'), isError: true);
      return;
    }
    final rate = _rateController.text.trim().isEmpty
        ? null
        : double.tryParse(_rateController.text.trim());
    setState(() => _saving = true);
    await ref.read(debtsProvider.notifier).add(Debt(
          name: name,
          principal: principal,
          interestRate: rate,
          dueDate: _dueDate?.toIso8601String(),
        ));
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t(ref, 'debts.newDebt'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _nameController,
            decoration: InputDecoration(labelText: t(ref, 'debts.namePlaceholder')),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _principalController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: t(ref, 'debts.principalPlaceholder')),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _rateController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: t(ref, 'debts.interestPlaceholder')),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: Text(
              _dueDate == null ? _ls(ref, 'noDueDate') : DateFormat.yMMMd().format(_dueDate!),
            ),
            trailing: TextButton(
              onPressed: _pickDueDate,
              child: Text(_ls(ref, 'dueDate')),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: const Icon(Icons.add),
              label: Text(t(ref, 'debts.addDebt')),
            ),
          ),
        ],
      ),
    );
  }
}
