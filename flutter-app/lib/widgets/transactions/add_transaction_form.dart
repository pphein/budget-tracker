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
import '../../providers/filter_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/templates_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../screens/budget/budget_limits_screen.dart';
import '../../screens/budget/envelope_budget_screen.dart';
import '../../screens/recurring/recurring_screen.dart';
import '../../screens/templates/templates_screen.dart';
import '../../screens/qr/qr_import_screen.dart';
import '../../screens/transactions/batch_receipt_screen.dart';
import '../../screens/transactions/csv_import_screen.dart';
import '../../utils/exchange_rate.dart';
import '../../utils/quick_add.dart';
import '../../utils/tag_colors.dart';
import '../common/account_select.dart';
import '../common/dropdown_picker.dart';
import '../common/num_pad.dart';
import '../common/tag_select.dart';
import '../common/toast.dart';
import 'attachment_menu.dart';
import 'txn_strings.dart';

final _intFmt = NumberFormat.decimalPattern();

String _amountToString(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

class _QuickFillEntry {
  final String label;
  final double amount;
  final String tagName;
  final String notes;
  final bool isTemplate;
  const _QuickFillEntry({
    required this.label,
    required this.amount,
    required this.tagName,
    this.notes = '',
    this.isTemplate = false,
  });
}

/// Shared add-transaction form used by both the Income and Expense tabs —
/// equivalent to the add-transaction section of the original App.js plus
/// AttachmentMenu.js.
class AddTransactionForm extends ConsumerStatefulWidget {
  final TransactionType type;
  const AddTransactionForm({super.key, required this.type});

  @override
  ConsumerState<AddTransactionForm> createState() => _AddTransactionFormState();
}

class _SplitRow {
  String? tagName;
  final TextEditingController amountController = TextEditingController();
  void dispose() => amountController.dispose();
}

class _AddTransactionFormState extends ConsumerState<AddTransactionForm> {
  final _quickAddController = TextEditingController();
  final _notesController = TextEditingController();
  String _amount = '';
  Tag? _tag;
  Account? _account;
  DateTime _date = DateTime.now();
  String? _attachmentPath;
  bool _cleared = false;
  bool _splitMode = false;
  List<_SplitRow> _splitRows = [_SplitRow(), _SplitRow()];
  String _txCurrency = 'MMK';
  ExchangeRates? _rates;

  Tag? _effectiveTag;
  Account? _effectiveAccount;

  @override
  void initState() {
    super.initState();
    // Currency row only appears once rates are available — matches web's
    // `{exchangeRates?.rates && (...)}` (App.js:1072), which likewise has no
    // feature-flag gate, just a data-availability one.
    fetchExchangeRates().then((r) {
      if (mounted && r != null) setState(() => _rates = r);
    });
  }

  @override
  void dispose() {
    _quickAddController.dispose();
    _notesController.dispose();
    for (final r in _splitRows) {
      r.dispose();
    }
    super.dispose();
  }

  Tag? _findTag(List<Tag> tags, String name) {
    for (final t in tags) {
      if (t.name == name) return t;
    }
    return null;
  }

  // Matches web's `handleQuickAddParse` (App.js:618-626) — it searches
  // ALL tags (any type), not just the current tab's, and switches tabs if the
  // matched tag implies a different type. [allTags] must be unfiltered.
  Future<void> _handleQuickAddFill(List<Tag> allTags) async {
    final text = _quickAddController.text;
    if (text.trim().isEmpty) return;
    // Transfers aren't a selectable tab, so exclude transfer-type tags —
    // web's AppTab-equivalent has no 'transfer' destination to switch to.
    final searchable = allTags.where((t) => t.type != TransactionType.transfer).toList();
    final result = parseQuickAdd(text, searchable);
    if (result?.tag != null && result!.tag!.type != widget.type) {
      ref.read(pendingQuickAddProvider.notifier).state =
          PendingQuickAdd(tag: result.tag!, amount: result.amount);
      ref.read(selectedTabProvider.notifier).state =
          result.tag!.type == TransactionType.income ? AppTab.income : AppTab.expense;
      _quickAddController.clear();
      return;
    }
    setState(() {
      if (result != null) {
        _amount = _amountToString(result.amount);
        if (result.tag != null) _tag = result.tag;
      }
      _quickAddController.clear();
    });
  }

  void _applyEntry(_QuickFillEntry entry, List<Tag> tags) {
    setState(() {
      _amount = _amountToString(entry.amount);
      _tag = _findTag(tags, entry.tagName) ??
          Tag(name: entry.tagName, type: widget.type, colorIndex: 0);
      if (entry.notes.isNotEmpty) _notesController.text = entry.notes;
    });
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
    final picked = await showTagSelect(context, tags: tags, type: widget.type);
    if (picked != null) setState(() => _tag = picked);
  }

  Future<void> _pickAccount(List<Account> accounts) async {
    final picked = await showAccountSelect(context, accounts: accounts);
    if (picked != null) setState(() => _account = picked);
  }

  Future<void> _handleAttachment() async {
    final featureFlags = ref.read(featureFlagsProvider).valueOrNull;
    final action = await showAttachmentMenu(
      context,
      ref,
      includeBatch: featureFlags?.receiptScan ?? false,
    );
    if (action == null) return;
    if (action == AttachmentAction.batch) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const BatchReceiptScreen()),
      );
      return;
    }
    final source = action == AttachmentAction.camera ? ImageSource.camera : ImageSource.gallery;
    final path = await pickAndStoreImage(source);
    if (path != null && mounted) setState(() => _attachmentPath = path);
  }

  // Matches web's handleSaveSplit (App.js:800-812): needs ≥2 valid rows
  // (category + amount > 0), posts each as its own transaction sharing the
  // form's current date/notes/account, then resets split state.
  Future<void> _handleSaveSplit(List<Tag> tags) async {
    final valid = _splitRows.where((r) {
      final amt = double.tryParse(r.amountController.text);
      return r.tagName != null && amt != null && amt > 0;
    }).toList();
    if (valid.length < 2) {
      showToast(context, tt(ref, 'txn.splitNeedsTwo'), isError: true);
      return;
    }
    for (final r in valid) {
      final tag = tags.firstWhere((t) => t.name == r.tagName, orElse: () => Tag(name: r.tagName!, type: widget.type, colorIndex: 0));
      await ref.read(transactionsProvider.notifier).add(Txn(
            date: _date.toIso8601String(),
            type: widget.type,
            accountId: _effectiveAccount?.id ?? 'cash',
            amount: double.parse(r.amountController.text),
            notes: _notesController.text.trim(),
            tag: tag.name,
          ));
    }
    if (!mounted) return;
    setState(() {
      _splitMode = false;
      for (final r in _splitRows) {
        r.dispose();
      }
      _splitRows = [_SplitRow(), _SplitRow()];
      _notesController.clear();
    });
    showToast(context, tt(ref, 'txn.splitSaved', n: valid.length));
  }

  // Matches web's handleScanReceipt's single-receipt path (App.js:385-437):
  // OCR the photo, and if it looks like a multi-line statement (≥2 date-line
  // matches) hand off to the batch-review screen instead of a direct fill.
  // Unlike web, a genuine single receipt is ALSO routed through that same
  // review screen rather than silently filling the form fields directly —
  // BatchReceiptScreen already exists, already handles exactly one photo
  // fine (its own doc comment notes this), and a review step before saving
  // money data is strictly safer than a silent direct-fill. Not replicating
  // web's no-review shortcut here is a deliberate choice, not an oversight.
  Future<void> _scanSingleReceipt() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(tt(ref, 'txn.camera')),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(tt(ref, 'txn.gallery')),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final file = await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (file == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => BatchReceiptScreen(initialFiles: [file])),
    );
  }

  // Web treats USD as rate 1 even though the underlying USD-base API
  // response has no literal "USD" key (App.js:631: `{...rates, USD: 1}`).
  double? _rateFor(String currency) {
    if (currency == 'USD') return _rates?.rates['USD'] ?? 1;
    return _rates?.rates[currency];
  }

  double? _convertedMmk() {
    final amountValue = double.tryParse(_amount);
    final mmkRate = _rates?.rates['MMK'];
    final currencyRate = _rateFor(_txCurrency);
    if (amountValue == null || mmkRate == null || currencyRate == null) return null;
    return amountValue * (mmkRate / currencyRate);
  }

  Future<void> _handleSave() async {
    final amountValue = double.tryParse(_amount);
    if (amountValue == null || amountValue <= 0) {
      showToast(context, tt(ref, 'txn.enterAmount'), isError: true);
      return;
    }
    if (_effectiveTag == null) {
      showToast(context, tt(ref, 'txn.selectCategoryFirst'), isError: true);
      return;
    }
    final featureFlags = ref.read(featureFlagsProvider).valueOrNull;

    // Matches web's handleAddTransaction (App.js:628-...): a non-MMK
    // currency converts to MMK for storage, keeping the original
    // amount/currency/rate alongside it.
    final isForeign = _txCurrency != 'MMK' && _rates != null;
    final storedAmount = isForeign ? (_convertedMmk() ?? amountValue) : amountValue;

    final txn = Txn(
      date: _date.toIso8601String(),
      type: widget.type,
      accountId: _effectiveAccount?.id ?? 'cash',
      amount: storedAmount,
      notes: _notesController.text.trim(),
      tag: _effectiveTag!.name,
      attachmentPath: _attachmentPath,
      cleared: (featureFlags?.reconciliation ?? false) ? _cleared : false,
      currency: isForeign ? _txCurrency : null,
      origAmount: isForeign ? amountValue : null,
      fxRate: isForeign ? storedAmount / amountValue : null,
    );
    await ref.read(transactionsProvider.notifier).add(txn);
    if (!mounted) return;
    setState(() {
      _amount = '';
      _notesController.clear();
      _attachmentPath = null;
      _cleared = false;
    });
    showToast(context, tt(ref, 'txn.saved'));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tagsAsync = ref.watch(tagsProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final templatesAsync = ref.watch(templatesProvider);
    final txnsAsync = ref.watch(transactionsProvider);
    final featureFlags = ref.watch(featureFlagsProvider).valueOrNull;

    final allTags = tagsAsync.valueOrNull ?? const <Tag>[];
    final tags = allTags.where((t) => t.type == widget.type).toList();

    final pendingFill = ref.watch(pendingQuickAddProvider);
    if (pendingFill != null && pendingFill.tag.type == widget.type) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _amount = _amountToString(pendingFill.amount);
          _tag = pendingFill.tag;
        });
        ref.read(pendingQuickAddProvider.notifier).state = null;
      });
    }
    final accounts = accountsAsync.valueOrNull ?? [];

    _effectiveTag =
        (_tag != null && tags.any((t) => t.name == _tag!.name)) ? _tag : (tags.isNotEmpty ? tags.first : null);
    _effectiveAccount = _account ??
        (accounts.isNotEmpty
            ? accounts.firstWhere((a) => a.id == 'cash', orElse: () => accounts.first)
            : null);

    final templates =
        (templatesAsync.valueOrNull ?? []).where((tpl) => tpl.type == widget.type).toList();
    final recentTxns = (txnsAsync.valueOrNull ?? [])
        .where((tx) => tx.type == widget.type && !tx.isDeleted)
        .toList();
    final seen = <String>{};
    final recent = <_QuickFillEntry>[];
    for (final tx in recentTxns) {
      final key = '${tx.tag}|${tx.amount}';
      if (recent.length >= 4) break;
      if (seen.add(key)) {
        recent.add(_QuickFillEntry(label: tx.tag, amount: tx.amount, tagName: tx.tag));
      }
    }
    final quickFillEntries = <_QuickFillEntry>[
      if (featureFlags?.templates ?? true)
        ...templates.map((tpl) => _QuickFillEntry(
              label: tpl.label,
              amount: tpl.amount,
              tagName: tpl.tag,
              notes: tpl.notes,
              isTemplate: true,
            )),
      ...recent,
    ];

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (quickFillEntries.isNotEmpty) ...[
              SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: quickFillEntries.length,
                  separatorBuilder: (context, i) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final entry = quickFillEntries[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _applyEntry(entry, tags),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: entry.isTemplate
                              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5)
                              : theme.colorScheme.surfaceContainerHighest,
                          border: entry.isTemplate
                              ? Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.4))
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(entry.label,
                                style: theme.textTheme.labelMedium, overflow: TextOverflow.ellipsis),
                            Text(_intFmt.format(entry.amount),
                                style: theme.textTheme.labelSmall
                                    ?.copyWith(color: theme.colorScheme.outline)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (featureFlags?.quickAdd ?? true) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _quickAddController,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: t(ref, 'form.quickAddPlaceholder'),
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _handleQuickAddFill(allTags),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => _handleQuickAddFill(allTags),
                    child: Text(t(ref, 'form.quickAddFill')),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],

            // Category
            _PickerButton(
              icon: _effectiveTag != null
                  ? CircleAvatar(
                      radius: 6, backgroundColor: colorForTagIndex(_effectiveTag!.colorIndex))
                  : const Icon(Icons.category_outlined, size: 18),
              label: _effectiveTag?.name ?? t(ref, 'form.selectTag'),
              onTap: () => _pickTag(tags),
            ),
            const SizedBox(height: 8),

            if (featureFlags?.accounts ?? true) ...[
              _PickerButton(
                icon: _effectiveAccount != null
                    ? CircleAvatar(
                        radius: 6, backgroundColor: colorForTagIndex(_effectiveAccount!.colorIndex))
                    : const Icon(Icons.account_balance_wallet_outlined, size: 18),
                label: _effectiveAccount?.name ?? t(ref, 'form.selectAccount'),
                onTap: () => _pickAccount(accounts),
              ),
              const SizedBox(height: 8),
            ],

            // Currency row — only when exchange rates are loaded, matches
            // web's no-feature-flag, data-availability-only gate.
            if (_rates != null) ...[
              Row(
                children: [
                  Text(tt(ref, 'txn.currency'),
                      style: Theme.of(context).textTheme.labelSmall),
                  const SizedBox(width: 4),
                  DropdownPicker<String>(
                    value: _txCurrency,
                    options: [
                      'MMK',
                      'USD',
                      ...(_rates!.rates.keys.where((c) => c != 'MMK' && c != 'USD')),
                    ],
                    labelOf: (c) => c,
                    onChanged: (c) => setState(() => _txCurrency = c),
                  ),
                  if (_txCurrency != 'MMK' && _amount.isNotEmpty && _rates!.rates['MMK'] != null) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '≈ ${_intFmt.format(_convertedMmk() ?? 0)} MMK',
                        style: Theme.of(context).textTheme.labelSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
            ],

            // Date | Amount | Save
            Row(
              children: [
                OutlinedButton(
                  onPressed: _pickDate,
                  child: Text(DateFormat('dd MMM').format(_date)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _pickAmount,
                    child: Text(
                      _amount.isEmpty ? t(ref, 'form.amount') : _intFmt.format(double.tryParse(_amount) ?? 0),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        widget.type == TransactionType.income ? Colors.green : Colors.red,
                  ),
                  onPressed: _handleSave,
                  child: Text(t(ref, 'form.save')),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Notes | Attachment
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _notesController,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: t(ref, 'form.note'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: _handleAttachment,
                  isSelected: _attachmentPath != null,
                  icon: const Icon(Icons.attach_file),
                ),
              ],
            ),

            if (_attachmentPath != null) ...[
              const SizedBox(height: 8),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(_attachmentPath!),
                      height: 90,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => setState(() => _attachmentPath = null),
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: theme.colorScheme.error,
                        child: Icon(Icons.close, size: 14, color: theme.colorScheme.onError),
                      ),
                    ),
                  ),
                ],
              ),
            ],

            if ((featureFlags?.split ?? false) && _splitMode) ...[
              const SizedBox(height: 8),
              _SplitPanel(
                rows: _splitRows,
                tags: tags,
                type: widget.type,
                onAddRow: () => setState(() => _splitRows = [..._splitRows, _SplitRow()]),
                onRemoveRow: (i) => setState(() {
                  _splitRows[i].dispose();
                  _splitRows = [..._splitRows]..removeAt(i);
                }),
                onCancel: () => setState(() => _splitMode = false),
                onSaveAll: () => _handleSaveSplit(tags),
              ),
            ],

            if ((featureFlags?.recurring ?? false) ||
                (featureFlags?.split ?? false) ||
                (featureFlags?.templates ?? false) ||
                ((featureFlags?.budgetLimits ?? false) && widget.type == TransactionType.expense) ||
                ((featureFlags?.envelopes ?? false) && widget.type == TransactionType.expense) ||
                (featureFlags?.csvImport ?? false) ||
                (featureFlags?.qrImport ?? false) ||
                (featureFlags?.receiptScan ?? false) ||
                (featureFlags?.reconciliation ?? false)) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (featureFlags?.recurring ?? false)
                    ActionChip(
                      label: Text(tt(ref, 'txn.recurring')),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const RecurringScreen()),
                      ),
                    ),
                  if (featureFlags?.split ?? false)
                    ChoiceChip(
                      label: Text(tt(ref, 'txn.split')),
                      selected: _splitMode,
                      onSelected: (v) => setState(() => _splitMode = v),
                    ),
                  if (featureFlags?.receiptScan ?? false)
                    ActionChip(
                      avatar: const Icon(Icons.document_scanner_outlined, size: 16),
                      label: Text(tt(ref, 'txn.scanReceipt')),
                      onPressed: _scanSingleReceipt,
                    ),
                  if (featureFlags?.templates ?? false)
                    ActionChip(
                      label: Text(tt(ref, 'txn.templates')),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const TemplatesScreen()),
                      ),
                    ),
                  if ((featureFlags?.budgetLimits ?? false) && widget.type == TransactionType.expense)
                    ActionChip(
                      label: Text(tt(ref, 'txn.budgetLimits')),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const BudgetLimitsScreen()),
                      ),
                    ),
                  if ((featureFlags?.envelopes ?? false) && widget.type == TransactionType.expense)
                    ActionChip(
                      label: Text(tt(ref, 'txn.envelopes')),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const EnvelopeBudgetScreen()),
                      ),
                    ),
                  if (featureFlags?.csvImport ?? false)
                    ActionChip(
                      avatar: const Icon(Icons.upload_file, size: 16),
                      label: Text(tt(ref, 'txn.csvImport')),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const CsvImportScreen()),
                      ),
                    ),
                  if (featureFlags?.qrImport ?? false)
                    ActionChip(
                      avatar: const Icon(Icons.qr_code_scanner, size: 16),
                      label: Text(tt(ref, 'txn.qrImport')),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const QrImportScreen()),
                      ),
                    ),
                  if (featureFlags?.reconciliation ?? false)
                    FilterChip(
                      label: Text(tt(ref, 'txn.cleared')),
                      selected: _cleared,
                      onSelected: (v) => setState(() => _cleared = v),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Split-transaction entry panel — matches web's inline split panel
/// (App.js:1192-1231): a category dropdown + amount field per row, a running
/// total, and Cancel/Save All.
class _SplitPanel extends ConsumerWidget {
  final List<_SplitRow> rows;
  final List<Tag> tags;
  final TransactionType type;
  final VoidCallback onAddRow;
  final ValueChanged<int> onRemoveRow;
  final VoidCallback onCancel;
  final VoidCallback onSaveAll;

  const _SplitPanel({
    required this.rows,
    required this.tags,
    required this.type,
    required this.onAddRow,
    required this.onRemoveRow,
    required this.onCancel,
    required this.onSaveAll,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final total = rows.fold<double>(0, (s, r) => s + (double.tryParse(r.amountController.text) ?? 0));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tt(ref, 'txn.splitTitle'),
              style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          for (var i = 0; i < rows.length; i++) ...[
            StatefulBuilder(builder: (context, setRowState) {
              final row = rows[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: row.tagName,
                        isExpanded: true,
                        isDense: true,
                        hint: Text(tt(ref, 'txn.category'), style: const TextStyle(fontSize: 12)),
                        items: [
                          for (final t in tags) DropdownMenuItem(value: t.name, child: Text(t.name, style: const TextStyle(fontSize: 12))),
                        ],
                        onChanged: (v) => setRowState(() => row.tagName = v),
                        decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: row.amountController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontSize: 12),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: tt(ref, 'txn.amount'),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        ),
                        onChanged: (_) => setRowState(() {}),
                      ),
                    ),
                    if (rows.length > 2)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () => onRemoveRow(i),
                      ),
                  ],
                ),
              );
            }),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: onAddRow,
                child: Text(tt(ref, 'txn.addRow'), style: const TextStyle(fontSize: 12)),
              ),
              Text('${tt(ref, 'txn.total')}: ${_intFmt.format(total)}',
                  style: theme.textTheme.labelSmall),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: onCancel, child: Text(t(ref, 'common.cancel'))),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: type == TransactionType.income ? Colors.green : Colors.red,
                ),
                onPressed: onSaveAll,
                child: Text(tt(ref, 'txn.saveAll')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PickerButton extends StatelessWidget {
  final Widget icon;
  final String label;
  final VoidCallback onTap;
  const _PickerButton({required this.icon, required this.label, required this.onTap});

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
