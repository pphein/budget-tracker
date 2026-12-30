import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../i18n/t.dart';
import '../../models/tag.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/tags_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../utils/receipt_parse.dart';
import '../../widgets/common/tag_select.dart';
import '../../widgets/common/toast.dart';
import '../../widgets/transactions/txn_strings.dart';

String _amountToString(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

class _EditableRow {
  TransactionType type;
  Tag? tag;
  String date; // ISO 8601
  bool include = true;
  final TextEditingController amountController;
  final TextEditingController notesController;

  _EditableRow({
    required this.type,
    this.tag,
    required this.date,
    String amount = '',
    String notes = '',
  })  : amountController = TextEditingController(text: amount),
        notesController = TextEditingController(text: notes);

  factory _EditableRow.fromStatement(StatementRow r) => _EditableRow(
        type: r.type,
        tag: r.tag,
        date: r.date.isEmpty ? DateTime.now().toIso8601String() : r.date,
        amount: r.amount == 0 ? '' : _amountToString(r.amount),
        notes: r.notes,
      );

  factory _EditableRow.fromReceipt(ParsedReceipt r) => _EditableRow(
        type: TransactionType.expense,
        tag: r.tag,
        date: r.date ?? DateTime.now().toIso8601String(),
        amount: r.amount != null ? _amountToString(r.amount!) : '',
        notes: r.merchantLine ?? '',
      );

  void dispose() {
    amountController.dispose();
    notesController.dispose();
  }
}

/// Photograph one or more receipts, OCR them, and review/edit the resulting
/// transaction rows before a bulk import — equivalent to the original app's
/// BatchReceiptModal.js (and its handleScanReceipt's single-receipt path,
/// since a single photo here just yields one review row).
class BatchReceiptScreen extends ConsumerStatefulWidget {
  /// Pre-picked photo(s) to process immediately on open — used by the
  /// add-transaction form's single-receipt "Scan Receipt" quick-action so
  /// the user doesn't have to pick the photo twice (once there, once here).
  final List<XFile>? initialFiles;
  const BatchReceiptScreen({super.key, this.initialFiles});

  @override
  ConsumerState<BatchReceiptScreen> createState() => _BatchReceiptScreenState();
}

class _BatchReceiptScreenState extends ConsumerState<BatchReceiptScreen> {
  final List<_EditableRow> _rows = [];
  bool _scanning = false;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialFiles;
    if (initial != null && initial.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _processImages(initial));
    }
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _addFromCamera() async {
    final file = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85);
    if (file != null) await _processImages([file]);
  }

  Future<void> _addFromGallery() async {
    final files = await ImagePicker().pickMultiImage(imageQuality: 85);
    if (files.isNotEmpty) await _processImages(files);
  }

  Future<void> _processImages(List<XFile> files) async {
    setState(() => _scanning = true);
    final allTags = ref.read(tagsProvider).valueOrNull ?? [];
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final newRows = <_EditableRow>[];
    try {
      for (final file in files) {
        final recognized = await recognizer.processImage(InputImage.fromFilePath(file.path));
        final text = recognized.text;
        final statementRows = parseStatementLines(text, allTags);
        if (statementRows.length >= 2) {
          newRows.addAll(statementRows.map(_EditableRow.fromStatement));
        } else {
          final expenseTags = allTags.where((t) => t.type == TransactionType.expense).toList();
          final parsed = parseReceiptText(text, expenseTags);
          if (parsed.amount != null) {
            newRows.add(_EditableRow.fromReceipt(parsed));
          }
        }
      }
    } finally {
      await recognizer.close();
    }
    if (!mounted) return;
    setState(() {
      _rows.addAll(newRows);
      _scanning = false;
    });
    if (newRows.isNotEmpty) {
      showToast(context, tt(ref, 'txn.foundRows', n: newRows.length));
    }
  }

  Future<void> _pickDate(_EditableRow row) async {
    final current = DateTime.tryParse(row.date) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => row.date = picked.toIso8601String());
  }

  Future<void> _pickTag(_EditableRow row, List<Tag> allTags) async {
    final picked = await showTagSelect(context, tags: allTags, type: row.type);
    if (picked != null) setState(() => row.tag = picked);
  }

  Future<void> _handleImport() async {
    final included = _rows
        .where((r) => r.include && r.tag != null && (double.tryParse(r.amountController.text) ?? 0) > 0)
        .toList();
    if (included.isEmpty) return;
    setState(() => _importing = true);
    for (final row in included) {
      final amount = double.parse(row.amountController.text);
      await ref.read(transactionsProvider.notifier).add(Txn(
            date: row.date,
            type: row.type,
            amount: amount,
            notes: row.notesController.text.trim(),
            tag: row.tag!.name,
          ));
    }
    if (!mounted) return;
    showToast(context, tt(ref, 'txn.importedN', n: included.length));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allTags = ref.watch(tagsProvider).valueOrNull ?? [];
    final dateFmt = DateFormat('dd MMM yyyy');
    final included = _rows
        .where((r) => r.include && r.tag != null && (double.tryParse(r.amountController.text) ?? 0) > 0)
        .length;

    return Scaffold(
      appBar: AppBar(title: Text(tt(ref, 'txn.batchReceiptTitle'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tt(ref, 'txn.batchReceiptDesc'),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _scanning ? null : _addFromCamera,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(tt(ref, 'txn.camera')),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _scanning ? null : _addFromGallery,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(tt(ref, 'txn.gallery')),
                    ),
                    if (_scanning) ...[
                      const SizedBox(width: 12),
                      const SizedBox(
                          width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 8),
                      Text(tt(ref, 'txn.scanning')),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _rows.isEmpty
                ? Center(
                    child: Text(tt(ref, 'txn.addImages'),
                        style: TextStyle(color: theme.colorScheme.outline)),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: _rows.length,
                    itemBuilder: (context, i) {
                      final row = _rows[i];
                      final typeTags = allTags.where((t) => t.type == row.type).toList();
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Opacity(
                            opacity: row.include ? 1 : 0.5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Checkbox(
                                      value: row.include,
                                      onChanged: (v) => setState(() => row.include = v ?? true),
                                    ),
                                    Expanded(
                                      child: TextField(
                                        controller: row.notesController,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          hintText: tt(ref, 'txn.description'),
                                          border: const OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: DropdownButtonFormField<TransactionType>(
                                        initialValue: row.type,
                                        decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                        items: const [
                                          DropdownMenuItem(
                                              value: TransactionType.expense, child: Text('Expense')),
                                          DropdownMenuItem(
                                              value: TransactionType.income, child: Text('Income')),
                                        ],
                                        onChanged: (v) {
                                          if (v == null) return;
                                          setState(() {
                                            row.type = v;
                                            row.tag = null;
                                          });
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        controller: row.amountController,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(decimal: true),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          hintText: t(ref, 'form.amount'),
                                          border: const OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () => _pickTag(row, typeTags),
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            row.tag?.name ?? t(ref, 'form.selectTag'),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton(
                                      onPressed: () => _pickDate(row),
                                      child: Text(dateFmt.format(DateTime.tryParse(row.date) ?? DateTime.now())),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton(
                onPressed: (included == 0 || _importing) ? null : _handleImport,
                child: Text(_importing ? tt(ref, 'txn.importing') : tt(ref, 'txn.importN', n: included)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
