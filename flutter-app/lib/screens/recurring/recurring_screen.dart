import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../i18n/t.dart';
import '../../models/account.dart';
import '../../models/recurring_rule.dart';
import '../../models/tag.dart';
import '../../models/transaction_type.dart';
import '../../providers/accounts_provider.dart';
import '../../providers/recurring_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../utils/tag_colors.dart';
import '../../widgets/common/account_select.dart';
import '../../widgets/common/skeleton_rows.dart';
import '../../widgets/common/tag_select.dart';

// Small local i18n map — screen-specific strings not present in strings.dart.
const Map<String, Map<String, String>> _strings = {
  'en': {
    'title': 'Recurring Transactions',
    'newRule': 'New Recurring',
    'editRule': 'Edit Recurring',
    'addButton': 'Add recurring transaction',
    'empty': 'No recurring transactions yet.',
    'amount': 'Amount',
    'notesOptional': 'Note (optional)',
    'selectCategory': 'Select category',
    'startNextDate': 'Start / Next date',
    'fromAccount': 'From account',
    'toAccount': 'To account',
    'accountsMustDiffer': 'From and To accounts must be different',
    'update': 'Update',
    'next': 'Next',
    'on': 'On',
    'off': 'Off',
    'daily': 'Daily',
    'weekly': 'Weekly',
    'monthly': 'Monthly',
    'yearly': 'Yearly',
    'income': 'Income',
    'expense': 'Expense',
    'transfer': 'Transfer',
  },
  'my': {
    'title': 'ထပ်ခါထပ်ခါ ငွေစာရင်းများ',
    'newRule': 'ထပ်ခါငွေစာရင်း အသစ်',
    'editRule': 'ထပ်ခါငွေစာရင်း ပြင်ဆင်မည်',
    'addButton': 'ထပ်ခါငွေစာရင်း ထည့်မည်',
    'empty': 'ထပ်ခါငွေစာရင်း မရှိသေးပါ။',
    'amount': 'ပမာဏ',
    'notesOptional': 'မှတ်ချက် (ရွေးချယ်ခွင့်)',
    'selectCategory': 'အမျိုးအစား ရွေးပါ',
    'startNextDate': 'စတင်/နောက်ထပ် ရက်စွဲ',
    'fromAccount': 'မှ အကောင့်',
    'toAccount': 'သို့ အကောင့်',
    'accountsMustDiffer': 'မှ နှင့် သို့ အကောင့်များ မတူညီရပါ',
    'update': 'မွမ်းမံမည်',
    'next': 'နောက်ထပ်',
    'on': 'ဖွင့်',
    'off': 'ပိတ်',
    'daily': 'နေ့စဉ်',
    'weekly': 'အပတ်စဉ်',
    'monthly': 'လစဉ်',
    'yearly': 'နှစ်စဉ်',
    'income': 'ဝင်ငွေ',
    'expense': 'အသုံးစရိတ်',
    'transfer': 'လွှဲပြောင်းငွေ',
  },
};

String _s(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _strings[lang]?[key] ?? _strings['en']![key] ?? key;
}

String _frequencyLabel(WidgetRef ref, RecurFrequency f) => switch (f) {
      RecurFrequency.daily => _s(ref, 'daily'),
      RecurFrequency.weekly => _s(ref, 'weekly'),
      RecurFrequency.monthly => _s(ref, 'monthly'),
      RecurFrequency.yearly => _s(ref, 'yearly'),
    };

String _typeLabel(WidgetRef ref, TransactionType type) => switch (type) {
      TransactionType.income => _s(ref, 'income'),
      TransactionType.expense => _s(ref, 'expense'),
      TransactionType.transfer => _s(ref, 'transfer'),
    };

int _colorIndexForTag(List<Tag> tags, String name) {
  for (final t in tags) {
    if (t.name == name) return t.colorIndex;
  }
  return 0;
}

class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rulesAsync = ref.watch(recurringProvider);
    final tagsAsync = ref.watch(tagsProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final flagsAsync = ref.watch(featureFlagsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(_s(ref, 'title'))),
      body: rulesAsync.when(
        loading: () => const Padding(padding: EdgeInsets.all(16), child: SkeletonRows()),
        error: (e, _) => Center(child: Text('$e')),
        data: (rules) {
          final tags = tagsAsync.valueOrNull ?? const <Tag>[];
          final accounts = accountsAsync.valueOrNull ?? const <Account>[];
          final featureAccounts = flagsAsync.valueOrNull?.accounts ?? false;

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            children: [
              if (rules.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(_s(ref, 'empty'),
                        style: Theme.of(context).textTheme.bodyMedium),
                  ),
                ),
              for (final rule in rules)
                _RuleCard(
                  rule: rule,
                  accounts: accounts,
                  onToggle: (v) =>
                      ref.read(recurringProvider.notifier).setActive(rule.id!, v),
                  onEdit: () => _openForm(context, ref,
                      tags: tags, accounts: accounts, featureAccounts: featureAccounts, editing: rule),
                  // Web deletes immediately on tap, no confirm/toast (RecurringModal.js).
                  onDelete: () => ref.read(recurringProvider.notifier).delete(rule.id!),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          final tags = tagsAsync.valueOrNull ?? const <Tag>[];
          final accounts = accountsAsync.valueOrNull ?? const <Account>[];
          final featureAccounts = flagsAsync.valueOrNull?.accounts ?? false;
          _openForm(context, ref, tags: tags, accounts: accounts, featureAccounts: featureAccounts);
        },
        icon: const Icon(Icons.add),
        label: Text(_s(ref, 'addButton')),
      ),
    );
  }

  void _openForm(
    BuildContext context,
    WidgetRef ref, {
    required List<Tag> tags,
    required List<Account> accounts,
    required bool featureAccounts,
    RecurringRule? editing,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _RuleForm(
        tags: tags,
        accounts: accounts,
        featureAccounts: featureAccounts,
        editing: editing,
      ),
    );
  }
}

class _RuleCard extends ConsumerWidget {
  final RecurringRule rule;
  final List<Account> accounts;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _RuleCard({
    required this.rule,
    required this.accounts,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  String _accountName(String? id) {
    for (final a in accounts) {
      if (a.id == id) return a.name;
    }
    return '—';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final fmt = NumberFormat.decimalPattern();
    final typeColor = switch (rule.type) {
      TransactionType.income => Colors.green,
      TransactionType.expense => Colors.red,
      TransactionType.transfer => Colors.blue,
    };

    return Opacity(
      opacity: rule.active ? 1 : 0.5,
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: typeColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _typeLabel(ref, rule.type),
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w600, color: typeColor),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(rule.tag,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(fmt.format(rule.amount),
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    if (rule.type == TransactionType.transfer)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '${_accountName(rule.accountId)} → ${_accountName(rule.toAccountId)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '${_frequencyLabel(ref, rule.frequency)} · ${_s(ref, 'next')}: ${rule.nextDate}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    if (rule.notes.isNotEmpty)
                      Text(rule.notes,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              Column(
                children: [
                  FilterChip(
                    label: Text(rule.active ? _s(ref, 'on') : _s(ref, 'off')),
                    selected: rule.active,
                    showCheckmark: false,
                    selectedColor: scheme.primaryContainer,
                    onSelected: onToggle,
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    onPressed: onEdit,
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline, size: 20, color: scheme.error),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuleForm extends ConsumerStatefulWidget {
  final List<Tag> tags;
  final List<Account> accounts;
  final bool featureAccounts;
  final RecurringRule? editing;

  const _RuleForm({
    required this.tags,
    required this.accounts,
    required this.featureAccounts,
    this.editing,
  });

  @override
  ConsumerState<_RuleForm> createState() => _RuleFormState();
}

class _RuleFormState extends ConsumerState<_RuleForm> {
  late TransactionType _type;
  String _tag = '';
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  RecurFrequency _frequency = RecurFrequency.monthly;
  late DateTime _nextDate;
  String _accountId = 'cash';
  String? _toAccountId;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _type = e.type;
      _tag = e.tag;
      _amountCtrl.text = _trimZero(e.amount);
      _notesCtrl.text = e.notes;
      _frequency = e.frequency;
      _nextDate = DateTime.tryParse(e.nextDate) ?? DateTime.now();
      _accountId = e.accountId ?? 'cash';
      _toAccountId = e.toAccountId;
    } else {
      _type = TransactionType.expense;
      _nextDate = DateTime.now();
    }
  }

  String _trimZero(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void dispose() {
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  bool get _canTransfer => widget.featureAccounts && widget.accounts.length > 1;

  List<TransactionType> get _types => _canTransfer
      ? [TransactionType.income, TransactionType.expense, TransactionType.transfer]
      : [TransactionType.income, TransactionType.expense];

  bool get _valid {
    final amount = double.tryParse(_amountCtrl.text);
    if (amount == null || amount <= 0 || _tag.isEmpty) return false;
    if (_type == TransactionType.transfer &&
        (_toAccountId == null || _toAccountId == _accountId)) {
      return false;
    }
    return true;
  }

  Future<void> _save() async {
    if (!_valid) return;
    final amount = double.parse(_amountCtrl.text);
    final dateStr = DateFormat('yyyy-MM-dd').format(_nextDate);
    final rule = RecurringRule(
      id: widget.editing?.id,
      active: widget.editing?.active ?? true,
      type: _type,
      tag: _tag,
      amount: amount,
      notes: _notesCtrl.text,
      accountId: widget.featureAccounts ? _accountId : null,
      toAccountId: _type == TransactionType.transfer ? _toAccountId : null,
      frequency: _frequency,
      nextDate: dateStr,
    );
    if (widget.editing != null) {
      await ref.read(recurringProvider.notifier).edit(rule);
    } else {
      await ref.read(recurringProvider.notifier).add(rule);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final typeTags = widget.tags.where((t) => t.type == _type).toList();
    final isEditing = widget.editing != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(isEditing ? _s(ref, 'editRule') : _s(ref, 'newRule'),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            SegmentedButton<TransactionType>(
              segments: _types
                  .map((t) => ButtonSegment(value: t, label: Text(_typeLabel(ref, t))))
                  .toList(),
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _tag = '';
              }),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final picked = await showTagSelect(context, tags: widget.tags, type: _type);
                if (picked != null) setState(() => _tag = picked.name);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: _s(ref, 'selectCategory'),
                  border: const OutlineInputBorder(),
                ),
                child: Row(
                  children: [
                    if (_tag.isNotEmpty) ...[
                      CircleAvatar(
                        radius: 6,
                        backgroundColor: colorForTagIndex(_colorIndexForTag(typeTags, _tag)),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(_tag.isEmpty ? _s(ref, 'selectCategory') : _tag),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: _s(ref, 'amount'),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            SegmentedButton<RecurFrequency>(
              segments: RecurFrequency.values
                  .map((f) => ButtonSegment(value: f, label: Text(_frequencyLabel(ref, f))))
                  .toList(),
              selected: {_frequency},
              onSelectionChanged: (s) => setState(() => _frequency = s.first),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _nextDate,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (picked != null) setState(() => _nextDate = picked);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: _s(ref, 'startNextDate'),
                  border: const OutlineInputBorder(),
                ),
                child: Text(DateFormat('yyyy-MM-dd').format(_nextDate)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              decoration: InputDecoration(
                labelText: _s(ref, 'notesOptional'),
                border: const OutlineInputBorder(),
              ),
            ),
            if (widget.featureAccounts) ...[
              const SizedBox(height: 12),
              if (_type == TransactionType.transfer) ...[
                Text(_s(ref, 'fromAccount'), style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 4),
                _AccountTile(
                  accounts: widget.accounts,
                  accountId: _accountId,
                  onTap: () async {
                    final picked = await showAccountSelect(context, accounts: widget.accounts);
                    if (picked != null) setState(() => _accountId = picked.id);
                  },
                ),
                const SizedBox(height: 10),
                Text(_s(ref, 'toAccount'), style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 4),
                _AccountTile(
                  accounts: widget.accounts,
                  accountId: _toAccountId,
                  onTap: () async {
                    final picked = await showAccountSelect(context, accounts: widget.accounts);
                    if (picked != null) setState(() => _toAccountId = picked.id);
                  },
                ),
                if (_toAccountId != null && _toAccountId == _accountId)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_s(ref, 'accountsMustDiffer'),
                        style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
                  ),
              ] else
                _AccountTile(
                  accounts: widget.accounts,
                  accountId: _accountId,
                  onTap: () async {
                    final picked = await showAccountSelect(context, accounts: widget.accounts);
                    if (picked != null) setState(() => _accountId = picked.id);
                  },
                ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(t(ref, 'common.cancel')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: _valid ? _save : null,
                    child: Text(isEditing ? _s(ref, 'update') : t(ref, 'common.add')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  final List<Account> accounts;
  final String? accountId;
  final VoidCallback onTap;

  const _AccountTile({required this.accounts, required this.accountId, required this.onTap});

  Account? _findAccount() {
    for (final a in accounts) {
      if (a.id == accountId) return a;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final account = _findAccount();
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: InputDecorator(
        decoration: const InputDecoration(border: OutlineInputBorder()),
        child: Row(
          children: [
            CircleAvatar(
              radius: 6,
              backgroundColor: colorForTagIndex(account?.colorIndex ?? 0),
            ),
            const SizedBox(width: 8),
            Text(account?.name ?? '—'),
          ],
        ),
      ),
    );
  }
}
