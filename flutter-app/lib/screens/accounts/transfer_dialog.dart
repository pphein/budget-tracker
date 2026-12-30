import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../i18n/t.dart';
import '../../models/account.dart';
import '../../models/tag.dart';
import '../../models/template.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/accounts_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../utils/tag_colors.dart';
import '../../widgets/common/account_select.dart';
import '../../widgets/common/num_pad.dart';
import '../../widgets/common/tag_select.dart';
import '../../widgets/common/toast.dart';

/// Small set of strings not already present in strings.dart. Kept local per
/// the shared-file boundary — same terse en/my shape as strings.dart's tr().
const Map<String, Map<String, String>> _local = {
  'en': {
    'transfer.saved': 'Transfer saved',
    'transfer.updated': 'Transfer updated',
    'transfer.category': 'Category',
    'transfer.date': 'Date',
    'transfer.amount': 'Amount',
    'transfer.note': 'Note',
    'transfer.notePlaceholder': 'Optional note',
    'transfer.amountPlaceholder': 'Enter amount',
    'transfer.selectCategory': 'Select category',
  },
  'my': {
    'transfer.saved': 'ငွေလွှဲပြောင်းမှု သိမ်းပြီးပါပြီ',
    'transfer.updated': 'ငွေလွှဲပြောင်းမှု ပြင်ပြီးပါပြီ',
    'transfer.category': 'အမျိုးအစား',
    'transfer.date': 'ရက်စွဲ',
    'transfer.amount': 'ပမာဏ',
    'transfer.note': 'မှတ်ချက်',
    'transfer.notePlaceholder': 'မှတ်ချက် (ရွေးချယ်ရန်)',
    'transfer.amountPlaceholder': 'ပမာဏထည့်ပါ',
    'transfer.selectCategory': 'အမျိုးအစားရွေးပါ',
  },
};

String _localFor(String lang, String key) =>
    _local[lang]?[key] ?? _local['en']![key] ?? key;

String _tl(WidgetRef ref, String key) =>
    _localFor(ref.watch(languageProvider).valueOrNull ?? 'en', key);

/// Shows the add/edit transfer dialog. Pass [existing] to edit a saved
/// transfer transaction; omit it to create a new one. Saves (or updates)
/// through [transactionsProvider] so the rest of the app stays in sync.
/// Opens the transfer dialog prefilled from a transfer-type quick-add
/// template — matches web's transfer-template quick-pick row
/// (App.js:1405-1422, `setEditingTransfer({tag, amount, notes, accountId,
/// toAccountId})`). Builds a transient, unsaved `Txn` (no `id`) so the
/// dialog's existing prefill logic applies the template's values but still
/// inserts a new transaction on save, rather than editing anything.
Future<void> showTransferDialogFromTemplate(BuildContext context, TxnTemplate template) {
  return showTransferDialog(
    context,
    existing: Txn(
      date: DateTime.now().toIso8601String(),
      type: TransactionType.transfer,
      accountId: template.accountId ?? 'cash',
      toAccountId: template.toAccountId,
      amount: template.amount,
      notes: template.notes,
      tag: template.tag,
    ),
  );
}

Future<void> showTransferDialog(BuildContext context, {Txn? existing}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _TransferDialogContent(existing: existing),
  );
  if (saved == true && context.mounted) {
    final container = ProviderScope.containerOf(context, listen: false);
    final lang = container.read(languageProvider).valueOrNull ?? 'en';
    showToast(
      context,
      // A template-prefilled transfer passes `existing` with no `id` (see
      // showTransferDialogFromTemplate) — that's still a new transaction, so
      // check `id`, not just non-null, for the correct toast wording.
      _localFor(lang, existing?.id != null ? 'transfer.updated' : 'transfer.saved'),
    );
  }
}

class _TransferDialogContent extends ConsumerStatefulWidget {
  final Txn? existing;
  const _TransferDialogContent({this.existing});

  @override
  ConsumerState<_TransferDialogContent> createState() => _TransferDialogContentState();
}

class _TransferDialogContentState extends ConsumerState<_TransferDialogContent> {
  late String _amount;
  late String _tagName;
  late DateTime _date;
  late final TextEditingController _notesController;
  late String _fromAccountId;
  String? _toAccountId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _amount = e != null ? _formatAmount(e.amount) : '';
    _tagName = e?.tag ?? '';
    _date = e?.dateTime ?? DateTime.now();
    _notesController = TextEditingController(text: e?.notes ?? '');
    _fromAccountId = e?.accountId ?? 'cash';
    _toAccountId = e?.toAccountId;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  static String _formatAmount(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    var s = v.toString();
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      s = s.replaceFirst(RegExp(r'\.$'), '');
    }
    return s;
  }

  Account? _findAccount(List<Account> accounts, String? id) {
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  bool get _sameAccount => _toAccountId != null && _toAccountId == _fromAccountId;

  bool get _canSave {
    final parsed = double.tryParse(_amount);
    return parsed != null && parsed > 0 && _toAccountId != null && !_sameAccount;
  }

  Future<void> _pickFrom(List<Account> accounts) async {
    final picked = await showAccountSelect(context, accounts: accounts);
    if (picked != null) setState(() => _fromAccountId = picked.id);
  }

  Future<void> _pickTo(List<Account> accounts) async {
    final picked = await showAccountSelect(context, accounts: accounts);
    if (picked != null) setState(() => _toAccountId = picked.id);
  }

  Future<void> _pickTag(List<Tag> tags) async {
    final picked = await showTagSelect(context, tags: tags, type: TransactionType.transfer);
    if (picked != null) setState(() => _tagName = picked.name);
  }

  Future<void> _pickAmount() async {
    final result = await showNumPad(context, initialValue: _amount);
    if (result != null) setState(() => _amount = result);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _date = DateTime(
            picked.year,
            picked.month,
            picked.day,
            _date.hour,
            _date.minute,
            _date.second,
          ));
    }
  }

  Future<void> _save() async {
    if (!_canSave || _saving) return;
    setState(() => _saving = true);
    final amount = double.parse(_amount);
    final existing = widget.existing;
    final base = existing ??
        Txn(
          date: _date.toIso8601String(),
          type: TransactionType.transfer,
          amount: amount,
          tag: _tagName,
        );
    final txn = base.copyWith(
      type: TransactionType.transfer,
      accountId: _fromAccountId,
      toAccountId: _toAccountId,
      amount: amount,
      tag: _tagName,
      notes: _notesController.text,
      date: _date.toIso8601String(),
    );
    if (existing != null && existing.id != null) {
      await ref.read(transactionsProvider.notifier).edit(existing.id!, txn);
    } else {
      await ref.read(transactionsProvider.notifier).add(txn);
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .labelMedium
              ?.copyWith(color: Theme.of(context).colorScheme.outline),
        ),
      );

  Widget _tappableField({required Widget child, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(10),
        ),
        child: child,
      ),
    );
  }

  Widget _accountChip(Account? account, String placeholder) {
    if (account == null) {
      return Text(placeholder, style: TextStyle(color: Theme.of(context).colorScheme.outline));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(radius: 6, backgroundColor: colorForTagIndex(account.colorIndex)),
        const SizedBox(width: 8),
        Text(account.name),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsProvider);
    final tagsAsync = ref.watch(tagsProvider);
    final accounts = accountsAsync.valueOrNull ?? const <Account>[];
    final tags = tagsAsync.valueOrNull ?? const <Tag>[];
    final fromAccount = _findAccount(accounts, _fromAccountId);
    final toAccount = _findAccount(accounts, _toAccountId);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.existing?.id != null
                        ? t(ref, 'transfer.editTitle')
                        : t(ref, 'transfer.addTitle'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              _fieldLabel(t(ref, 'transfer.fromAccount')),
              _tappableField(
                onTap: () => _pickFrom(accounts),
                child: _accountChip(fromAccount, t(ref, 'transfer.fromAccount')),
              ),
              const SizedBox(height: 14),

              _fieldLabel(t(ref, 'transfer.toAccount')),
              _tappableField(
                onTap: () => _pickTo(accounts),
                child: _accountChip(toAccount, t(ref, 'transfer.toAccount')),
              ),
              if (_sameAccount)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    t(ref, 'transfer.sameAccountError'),
                    style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 14),

              _fieldLabel(_tl(ref, 'transfer.category')),
              _tappableField(
                onTap: () => _pickTag(tags),
                child: Text(
                  _tagName.isEmpty ? _tl(ref, 'transfer.selectCategory') : _tagName,
                  style: _tagName.isEmpty
                      ? TextStyle(color: Theme.of(context).colorScheme.outline)
                      : null,
                ),
              ),
              const SizedBox(height: 14),

              _fieldLabel(_tl(ref, 'transfer.date')),
              _tappableField(
                onTap: _pickDate,
                child: Text(DateFormat('dd MMM yyyy').format(_date)),
              ),
              const SizedBox(height: 14),

              _fieldLabel(_tl(ref, 'transfer.amount')),
              _tappableField(
                onTap: _pickAmount,
                child: Text(
                  _amount.isEmpty ? _tl(ref, 'transfer.amountPlaceholder') : _amount,
                  style: _amount.isEmpty
                      ? TextStyle(color: Theme.of(context).colorScheme.outline)
                      : Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 14),

              _fieldLabel(_tl(ref, 'transfer.note')),
              TextField(
                controller: _notesController,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: _tl(ref, 'transfer.notePlaceholder'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: Text(t(ref, 'common.cancel')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _canSave && !_saving ? _save : null,
                      child: Text(t(ref, 'common.save')),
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
}
