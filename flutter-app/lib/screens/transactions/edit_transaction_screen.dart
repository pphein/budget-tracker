import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../i18n/t.dart';
import '../../models/account.dart';
import '../../models/tag.dart';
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
import '../../widgets/transactions/attachment_menu.dart';
import '../../widgets/transactions/txn_strings.dart';

final _intFmt = NumberFormat.decimalPattern();

/// Full edit screen for an existing transaction — equivalent to the original
/// app's EditTransactionModal.js, extended with an inline toggle to convert
/// the record to/from a transfer (transfers set `toAccountId`; the dedicated
/// Transfer list/editor itself belongs to another feature batch).
class EditTransactionScreen extends ConsumerStatefulWidget {
  final Txn txn;
  const EditTransactionScreen({super.key, required this.txn});

  @override
  ConsumerState<EditTransactionScreen> createState() => _EditTransactionScreenState();
}

class _EditTransactionScreenState extends ConsumerState<EditTransactionScreen> {
  late final TransactionType _originalType = widget.txn.type;
  late bool _isTransfer = widget.txn.type == TransactionType.transfer;
  Tag? _tag;
  Account? _account;
  Account? _toAccount;
  late DateTime _date = widget.txn.dateTime;
  late String _amount = _amountToString(widget.txn.amount);
  late final TextEditingController _notesController =
      TextEditingController(text: widget.txn.notes);
  String? _attachmentPath;
  late bool _cleared = widget.txn.cleared;
  bool _initializedRefs = false;

  static String _amountToString(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void initState() {
    super.initState();
    _attachmentPath = widget.txn.attachmentPath;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickAmount() async {
    final result = await showNumPad(context, initialValue: _amount);
    if (result != null) setState(() => _amount = result);
  }

  Future<void> _pickTag(List<Tag> tags) async {
    final type = _isTransfer ? TransactionType.transfer : _originalType;
    final picked = await showTagSelect(context, tags: tags, type: type);
    if (picked != null) setState(() => _tag = picked);
  }

  Future<void> _pickAccount(List<Account> accounts) async {
    final picked = await showAccountSelect(context, accounts: accounts);
    if (picked != null) setState(() => _account = picked);
  }

  Future<void> _pickToAccount(List<Account> accounts) async {
    final picked = await showAccountSelect(context, accounts: accounts);
    if (picked != null) setState(() => _toAccount = picked);
  }

  Future<void> _handleAttachment() async {
    final action = await showAttachmentMenu(context, ref, includeBatch: false);
    if (action == null || action == AttachmentAction.batch) return;
    final source = action == AttachmentAction.camera ? ImageSource.camera : ImageSource.gallery;
    final path = await pickAndStoreImage(source);
    if (path != null && mounted) setState(() => _attachmentPath = path);
  }

  Future<void> _handleSave(Tag? effectiveTag, Account? effectiveAccount) async {
    final amountValue = double.tryParse(_amount);
    if (amountValue == null || amountValue <= 0) {
      showToast(context, tt(ref, 'txn.enterAmount'), isError: true);
      return;
    }
    if (effectiveTag == null) {
      showToast(context, tt(ref, 'txn.selectCategoryFirst'), isError: true);
      return;
    }
    if (_isTransfer && (_toAccount == null || _toAccount!.id == (effectiveAccount?.id ?? 'cash'))) {
      showToast(context, t(ref, 'transfer.sameAccountError'), isError: true);
      return;
    }
    final featureFlags = ref.read(featureFlagsProvider).valueOrNull;
    final updated = widget.txn.copyWith(
      type: _isTransfer ? TransactionType.transfer : _originalType,
      accountId: effectiveAccount?.id ?? 'cash',
      toAccountId: _isTransfer ? _toAccount!.id : null,
      clearToAccount: !_isTransfer,
      date: _date.toIso8601String(),
      amount: amountValue,
      notes: _notesController.text.trim(),
      tag: effectiveTag.name,
      attachmentPath: _attachmentPath,
      clearAttachment: _attachmentPath == null,
      cleared: (featureFlags?.reconciliation ?? false) ? _cleared : widget.txn.cleared,
    );
    if (widget.txn.id == null) return;
    await ref.read(transactionsProvider.notifier).edit(widget.txn.id!, updated);
    if (!mounted) return;
    showToast(context, tt(ref, 'txn.updated'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tagsAsync = ref.watch(tagsProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final featureFlags = ref.watch(featureFlagsProvider).valueOrNull;

    final allTags = tagsAsync.valueOrNull ?? [];
    final accounts = accountsAsync.valueOrNull ?? [];
    final activeType = _isTransfer ? TransactionType.transfer : _originalType;
    final tags = allTags.where((tg) => tg.type == activeType).toList();

    if (!_initializedRefs) {
      _initializedRefs = true;
      final existing = allTags.where((tg) => tg.name == widget.txn.tag);
      _tag = existing.isNotEmpty ? existing.first : null;
      final existingAcct = accounts.where((a) => a.id == widget.txn.accountId);
      _account = existingAcct.isNotEmpty ? existingAcct.first : null;
      if (widget.txn.toAccountId != null) {
        final existingTo = accounts.where((a) => a.id == widget.txn.toAccountId);
        _toAccount = existingTo.isNotEmpty ? existingTo.first : null;
      }
    }

    final effectiveTag =
        (_tag != null && tags.any((tg) => tg.name == _tag!.name)) ? _tag : (tags.isNotEmpty ? tags.first : null);
    final effectiveAccount = _account ??
        (accounts.isNotEmpty
            ? accounts.firstWhere((a) => a.id == 'cash', orElse: () => accounts.first)
            : null);

    final canTransfer = (featureFlags?.accounts ?? false) && accounts.length > 1;

    return Scaffold(
      appBar: AppBar(title: Text(tt(ref, 'txn.editTitle'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (canTransfer)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tt(ref, 'txn.makeTransfer')),
              value: _isTransfer,
              onChanged: (v) => setState(() {
                _isTransfer = v;
                _tag = null;
              }),
            ),
          Text(t(ref, 'form.selectTag'), style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          _PickerTile(
            icon: effectiveTag != null
                ? CircleAvatar(radius: 6, backgroundColor: colorForTagIndex(effectiveTag.colorIndex))
                : const Icon(Icons.category_outlined, size: 18),
            label: effectiveTag?.name ?? t(ref, 'form.selectTag'),
            onTap: () => _pickTag(tags),
          ),
          const SizedBox(height: 16),

          if (featureFlags?.accounts ?? true) ...[
            Text(_isTransfer ? t(ref, 'transfer.fromAccount') : t(ref, 'form.selectAccount'),
                style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            _PickerTile(
              icon: effectiveAccount != null
                  ? CircleAvatar(radius: 6, backgroundColor: colorForTagIndex(effectiveAccount.colorIndex))
                  : const Icon(Icons.account_balance_wallet_outlined, size: 18),
              label: effectiveAccount?.name ?? t(ref, 'form.selectAccount'),
              onTap: () => _pickAccount(accounts),
            ),
            const SizedBox(height: 16),
          ],

          if (_isTransfer) ...[
            Text(t(ref, 'transfer.toAccount'), style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            _PickerTile(
              icon: _toAccount != null
                  ? CircleAvatar(radius: 6, backgroundColor: colorForTagIndex(_toAccount!.colorIndex))
                  : const Icon(Icons.account_balance_wallet_outlined, size: 18),
              label: _toAccount?.name ?? t(ref, 'transfer.toAccount'),
              onTap: () => _pickToAccount(accounts),
            ),
            const SizedBox(height: 16),
          ],

          Text(tt(ref, 'txn.date'), style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          OutlinedButton(
            onPressed: _pickDate,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(DateFormat('dd MMM yyyy').format(_date)),
            ),
          ),
          const SizedBox(height: 16),

          Text(t(ref, 'form.amount'), style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          OutlinedButton(
            onPressed: _pickAmount,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _amount.isEmpty ? t(ref, 'form.amount') : _intFmt.format(double.tryParse(_amount) ?? 0),
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text(t(ref, 'form.note'), style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          TextField(
            controller: _notesController,
            decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),

          if (featureFlags?.reconciliation ?? false)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tt(ref, 'txn.cleared')),
              value: _cleared,
              onChanged: (v) => setState(() => _cleared = v),
            ),

          Text(tt(ref, 'txn.receiptPhoto'), style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _handleAttachment,
                icon: const Icon(Icons.camera_alt_outlined, size: 18),
                label: Text(_attachmentPath != null ? tt(ref, 'txn.changePhoto') : tt(ref, 'txn.addPhoto')),
              ),
              if (_attachmentPath != null) ...[
                const SizedBox(width: 12),
                TextButton(
                  onPressed: () => setState(() => _attachmentPath = null),
                  child: Text(tt(ref, 'txn.remove')),
                ),
              ],
            ],
          ),
          if (_attachmentPath != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(File(_attachmentPath!), height: 120, fit: BoxFit.cover),
            ),
          ],

          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(t(ref, 'common.cancel')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => _handleSave(effectiveTag, effectiveAccount),
                  child: Text(t(ref, 'form.save')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  final Widget icon;
  final String label;
  final VoidCallback onTap;
  const _PickerTile({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            icon,
            const SizedBox(width: 8),
            Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
            const Icon(Icons.chevron_right, size: 18),
          ],
        ),
      ),
    );
  }
}
