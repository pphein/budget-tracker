import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/account.dart';
import '../../models/tag.dart';
import '../../models/template.dart';
import '../../models/transaction_type.dart';
import '../../providers/accounts_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/templates_provider.dart';
import '../../utils/tag_colors.dart';
import '../../widgets/common/account_select.dart';
import '../../widgets/common/skeleton_rows.dart';
import '../../widgets/common/tag_select.dart';

// Small local i18n map — screen-specific strings not present in strings.dart.
const Map<String, Map<String, String>> _strings = {
  'en': {
    'title': 'Templates',
    'newTemplate': 'New Template',
    'labelOptional': 'Label (optional)',
    'selectCategory': 'Select category…',
    'amount': 'Amount',
    'notesOptional': 'Note (optional)',
    'saveTemplate': 'Save Template',
    'accountsMustDiffer': 'From and To accounts must be different',
    'empty': 'No templates yet.',
    'income': 'Income',
    'expense': 'Expense',
    'transfer': 'Transfer',
  },
  'my': {
    'title': 'တွင်ကျယ်စံနမူနာများ',
    'newTemplate': 'စံနမူနာ အသစ်',
    'labelOptional': 'အမည် (ရွေးချယ်ခွင့်)',
    'selectCategory': 'အမျိုးအစား ရွေးပါ…',
    'amount': 'ပမာဏ',
    'notesOptional': 'မှတ်ချက် (ရွေးချယ်ခွင့်)',
    'saveTemplate': 'စံနမူနာ သိမ်းမည်',
    'accountsMustDiffer': 'မှ နှင့် သို့ အကောင့်များ မတူညီရပါ',
    'empty': 'စံနမူနာ မရှိသေးပါ။',
    'income': 'ဝင်ငွေ',
    'expense': 'အသုံးစရိတ်',
    'transfer': 'လွှဲပြောင်းငွေ',
  },
};

String _s(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _strings[lang]?[key] ?? _strings['en']![key] ?? key;
}

String _typeLabel(WidgetRef ref, TransactionType type) => switch (type) {
      TransactionType.income => _s(ref, 'income'),
      TransactionType.expense => _s(ref, 'expense'),
      TransactionType.transfer => _s(ref, 'transfer'),
    };

String _accountName(List<Account> accounts, String? id) {
  for (final a in accounts) {
    if (a.id == id) return a.name;
  }
  return '—';
}

class TemplatesScreen extends ConsumerStatefulWidget {
  const TemplatesScreen({super.key});

  @override
  ConsumerState<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends ConsumerState<TemplatesScreen> {
  TransactionType _type = TransactionType.expense;
  String _tag = '';
  final _labelCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _accountId = 'cash';
  String? _toAccountId;

  @override
  void dispose() {
    _labelCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  bool _canTransfer(bool featureAccounts, List<Account> accounts) =>
      featureAccounts && accounts.length > 1;

  List<TransactionType> _types(bool canTransfer) => canTransfer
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

  Future<void> _save(bool featureAccounts) async {
    if (!_valid) return;
    final amount = double.parse(_amountCtrl.text);
    final label = _labelCtrl.text.trim().isNotEmpty
        ? _labelCtrl.text.trim()
        : '$_tag ${_trimZero(amount)}';
    final template = TxnTemplate(
      type: _type,
      label: label,
      tag: _tag,
      amount: amount,
      notes: _notesCtrl.text,
      accountId: _type == TransactionType.transfer && featureAccounts ? _accountId : null,
      toAccountId: _type == TransactionType.transfer ? _toAccountId : null,
    );
    await ref.read(templatesProvider.notifier).add(template);
    setState(() {
      _labelCtrl.clear();
      _tag = '';
      _amountCtrl.clear();
      _notesCtrl.clear();
      _accountId = 'cash';
      _toAccountId = null;
    });
  }

  String _trimZero(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  Widget build(BuildContext context) {
    final templatesAsync = ref.watch(templatesProvider);
    final tagsAsync = ref.watch(tagsProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final flagsAsync = ref.watch(featureFlagsProvider);
    final fmt = NumberFormat.decimalPattern();

    final tags = tagsAsync.valueOrNull ?? const <Tag>[];
    final accounts = accountsAsync.valueOrNull ?? const <Account>[];
    final featureAccounts = flagsAsync.valueOrNull?.accounts ?? false;
    final canTransfer = _canTransfer(featureAccounts, accounts);
    final typeTags = tags.where((t) => t.type == _type).toList();

    return Scaffold(
      appBar: AppBar(title: Text(_s(ref, 'title'))),
      body: templatesAsync.when(
        loading: () => const Padding(padding: EdgeInsets.all(16), child: SkeletonRows()),
        error: (e, _) => Center(child: Text('$e')),
        data: (templates) {
          final incTpl = templates.where((t) => t.type == TransactionType.income).toList();
          final expTpl = templates.where((t) => t.type == TransactionType.expense).toList();
          final trfTpl = templates.where((t) => t.type == TransactionType.transfer).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_s(ref, 'newTemplate'),
                          style: Theme.of(context).textTheme.labelLarge),
                      const SizedBox(height: 8),
                      SegmentedButton<TransactionType>(
                        segments: _types(canTransfer)
                            .map((t) => ButtonSegment(value: t, label: Text(_typeLabel(ref, t))))
                            .toList(),
                        selected: {_type},
                        onSelectionChanged: (s) => setState(() {
                          _type = s.first;
                          _tag = '';
                        }),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _labelCtrl,
                        decoration: InputDecoration(
                          labelText: _s(ref, 'labelOptional'),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      if (featureAccounts && _type == TransactionType.transfer) ...[
                        const SizedBox(height: 10),
                        _AccountTile(
                          accounts: accounts,
                          accountId: _accountId,
                          onTap: () async {
                            final picked = await showAccountSelect(context, accounts: accounts);
                            if (picked != null) setState(() => _accountId = picked.id);
                          },
                        ),
                        const SizedBox(height: 10),
                        _AccountTile(
                          accounts: accounts,
                          accountId: _toAccountId,
                          onTap: () async {
                            final picked = await showAccountSelect(context, accounts: accounts);
                            if (picked != null) setState(() => _toAccountId = picked.id);
                          },
                        ),
                        if (_toAccountId != null && _toAccountId == _accountId)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(_s(ref, 'accountsMustDiffer'),
                                style: TextStyle(
                                    color: Theme.of(context).colorScheme.error, fontSize: 12)),
                          ),
                      ],
                      const SizedBox(height: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          final picked = await showTagSelect(context, tags: tags, type: _type);
                          if (picked != null) setState(() => _tag = picked.name);
                        },
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: _s(ref, 'selectCategory'),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          child: Row(
                            children: [
                              if (_tag.isNotEmpty) ...[
                                CircleAvatar(
                                  radius: 6,
                                  backgroundColor:
                                      colorForTagIndex(_colorIndexForTag(typeTags, _tag)),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Text(_tag.isEmpty ? _s(ref, 'selectCategory') : _tag),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: _s(ref, 'amount'),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _notesCtrl,
                        decoration: InputDecoration(
                          labelText: _s(ref, 'notesOptional'),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: _valid ? () => _save(featureAccounts) : null,
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(_s(ref, 'saveTemplate')),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              for (final entry in [
                (_s(ref, 'expense'), expTpl),
                (_s(ref, 'income'), incTpl),
                (_s(ref, 'transfer'), trfTpl),
              ])
                if (entry.$2.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6, left: 4),
                          child: Text(entry.$1,
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
                        ),
                        for (final tpl in entry.$2)
                          _TemplateTile(
                            tpl: tpl,
                            accounts: accounts,
                            fmt: fmt,
                            // Web deletes immediately on tap, no confirm/toast (TemplatesModal.js).
                            onDelete: () => ref.read(templatesProvider.notifier).delete(tpl.id!),
                          ),
                      ],
                    ),
                  ),
              if (templates.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text(_s(ref, 'empty'))),
                ),
            ],
          );
        },
      ),
    );
  }
}

int _colorIndexForTag(List<Tag> tags, String name) {
  for (final t in tags) {
    if (t.name == name) return t.colorIndex;
  }
  return 0;
}

class _TemplateTile extends StatelessWidget {
  final TxnTemplate tpl;
  final List<Account> accounts;
  final NumberFormat fmt;
  final VoidCallback onDelete;

  const _TemplateTile({
    required this.tpl,
    required this.accounts,
    required this.fmt,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      if (tpl.type == TransactionType.transfer)
        '${_accountName(accounts, tpl.accountId)} → ${_accountName(accounts, tpl.toAccountId)}',
      '${tpl.tag} · ${fmt.format(tpl.amount)} MMK',
      if (tpl.notes.isNotEmpty) tpl.notes,
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        dense: true,
        title: Text(tpl.label),
        subtitle: Text(subtitleParts.join(' · ')),
        trailing: IconButton(
          icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
          onPressed: onDelete,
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

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: InputDecorator(
        decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
        child: Row(
          children: [
            CircleAvatar(
              radius: 6,
              backgroundColor: colorForTagIndex(
                  accounts.where((a) => a.id == accountId).isEmpty
                      ? 0
                      : accounts.firstWhere((a) => a.id == accountId).colorIndex),
            ),
            const SizedBox(width: 8),
            Text(_accountName(accounts, accountId)),
          ],
        ),
      ),
    );
  }
}
