import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/t.dart';
import '../../models/account.dart';
import '../../models/tag.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/accounts_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../widgets/common/toast.dart';
import '../../widgets/transactions/txn_strings.dart';

const String _skip = '';

/// CSV import with column mapping + default fallbacks — equivalent to the
/// original app's CSVImportModal.js.
class CsvImportScreen extends ConsumerStatefulWidget {
  const CsvImportScreen({super.key});

  @override
  ConsumerState<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends ConsumerState<CsvImportScreen> {
  List<String> _headers = [];
  List<List<String>>? _rows;

  String _colAmt = _skip;
  String _colDate = _skip;
  String _colTag = _skip;
  String _colNotes = _skip;
  String _colType = _skip;
  String _colFromAcct = _skip;
  String _colToAcct = _skip;

  String _defType = 'expense';
  String? _defTag;
  String _defFromAcct = 'cash';
  String? _defToAcct;

  bool _importing = false;
  int? _resultCount;

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
      withData: true,
    );
    final file = result?.files.firstOrNull;
    if (file == null) return;

    String text;
    if (file.bytes != null) {
      text = utf8.decode(file.bytes!, allowMalformed: true);
    } else if (file.path != null) {
      text = await File(file.path!).readAsString();
    } else {
      return;
    }

    final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final parsed = const CsvToListConverter(shouldParseNumbers: false, eol: '\n')
        .convert(normalized)
        .map((row) => row.map((c) => c.toString().trim()).toList())
        .where((row) => row.any((c) => c.isNotEmpty))
        .toList();
    if (parsed.length < 2) return;

    setState(() {
      _headers = parsed.first;
      _rows = parsed.sublist(1);
      _resultCount = null;
    });
  }

  Future<void> _handleImport(List<Tag> allTags, List<Account> accounts, bool canTransfer) async {
    final rows = _rows;
    if (rows == null || _colAmt == _skip) return;
    setState(() => _importing = true);

    final tagByLowerName = {for (final t in allTags) t.name.toLowerCase(): t.name};
    int imported = 0;

    String? cell(List<String> row, String col) {
      if (col == _skip) return null;
      final i = _headers.indexOf(col);
      if (i < 0 || i >= row.length) return null;
      return row[i];
    }

    for (final row in rows) {
      final amtRaw = cell(row, _colAmt)?.replaceAll(RegExp(r'[^0-9.\-]'), '');
      final amount = amtRaw == null ? null : double.tryParse(amtRaw);
      if (amount == null || amount <= 0) continue;

      final tagRaw = cell(row, _colTag) ?? _defTag;
      final tagName = tagByLowerName[(tagRaw ?? '').toLowerCase()] ?? _defTag ?? allTags.firstOrNull?.name;
      if (tagName == null) continue;

      final dateRaw = cell(row, _colDate);
      var date = DateTime.now();
      if (dateRaw != null && dateRaw.isNotEmpty) {
        date = DateTime.tryParse(dateRaw) ?? date;
      }

      final notes = cell(row, _colNotes) ?? '';
      final typeRaw = (cell(row, _colType) ?? _defType).toLowerCase();
      final recognizedTypes = canTransfer ? ['income', 'expense', 'transfer'] : ['income', 'expense'];
      final typeStr = recognizedTypes.contains(typeRaw) ? typeRaw : _defType;
      final type = transactionTypeFromString(typeStr);

      if (type == TransactionType.transfer) {
        String matchAccount(String? raw, String fallbackId) {
          if (raw == null) return fallbackId;
          final found = accounts.where((a) => a.name.toLowerCase() == raw.toLowerCase());
          return found.isNotEmpty ? found.first.id : fallbackId;
        }

        final accountId = matchAccount(cell(row, _colFromAcct), _defFromAcct);
        final toAccountId = matchAccount(cell(row, _colToAcct), _defToAcct ?? '');
        if (toAccountId.isEmpty || toAccountId == accountId) continue;
        await ref.read(transactionsProvider.notifier).add(Txn(
              date: date.toIso8601String(),
              type: type,
              accountId: accountId,
              toAccountId: toAccountId,
              amount: amount,
              notes: notes,
              tag: tagName,
            ));
        imported++;
        continue;
      }

      await ref.read(transactionsProvider.notifier).add(Txn(
            date: date.toIso8601String(),
            type: type,
            amount: amount,
            notes: notes,
            tag: tagName,
          ));
      imported++;
    }

    if (!mounted) return;
    setState(() {
      _importing = false;
      _resultCount = imported;
    });
    showToast(context, tt(ref, 'txn.importedN', n: imported));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tagsAsync = ref.watch(tagsProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final featureFlags = ref.watch(featureFlagsProvider).valueOrNull;

    final allTags = tagsAsync.valueOrNull ?? [];
    final accounts = accountsAsync.valueOrNull ?? [];
    final canTransfer = (featureFlags?.accounts ?? false) && accounts.length > 1;
    final rows = _rows;

    return Scaffold(
      appBar: AppBar(title: Text(tt(ref, 'txn.csvImport'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InkWell(
            onTap: _pickFile,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 28),
              decoration: BoxDecoration(
                border: Border.all(color: theme.colorScheme.outlineVariant, width: 1.5),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(Icons.upload_file, size: 36, color: theme.colorScheme.outline),
                  const SizedBox(height: 8),
                  Text(tt(ref, 'txn.selectCsvFile')),
                ],
              ),
            ),
          ),
          if (rows != null) ...[
            const SizedBox(height: 16),
            Text(tt(ref, 'txn.rowsDetected', n: rows.length), style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            Text(tt(ref, 'txn.mapColumns'),
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _ColSelect(
                  label: tt(ref, 'txn.amountRequired'),
                  value: _colAmt,
                  headers: _headers,
                  onChanged: (v) => setState(() => _colAmt = v),
                ),
                _ColSelect(
                  label: tt(ref, 'txn.date'),
                  value: _colDate,
                  headers: _headers,
                  onChanged: (v) => setState(() => _colDate = v),
                ),
                _ColSelect(
                  label: tt(ref, 'txn.category'),
                  value: _colTag,
                  headers: _headers,
                  onChanged: (v) => setState(() => _colTag = v),
                ),
                _ColSelect(
                  label: tt(ref, 'txn.notes'),
                  value: _colNotes,
                  headers: _headers,
                  onChanged: (v) => setState(() => _colNotes = v),
                ),
                _ColSelect(
                  label: tt(ref, 'txn.typeCol'),
                  value: _colType,
                  headers: _headers,
                  onChanged: (v) => setState(() => _colType = v),
                ),
                if (canTransfer) ...[
                  _ColSelect(
                    label: tt(ref, 'txn.fromAccount'),
                    value: _colFromAcct,
                    headers: _headers,
                    onChanged: (v) => setState(() => _colFromAcct = v),
                  ),
                  _ColSelect(
                    label: t(ref, 'transfer.toAccount'),
                    value: _colToAcct,
                    headers: _headers,
                    onChanged: (v) => setState(() => _colToAcct = v),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            Text(tt(ref, 'txn.defaults'),
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _LabeledDropdown<String>(
                  label: tt(ref, 'txn.defaultType'),
                  value: _defType,
                  items: [
                    'expense',
                    'income',
                    if (canTransfer) 'transfer',
                  ],
                  labelOf: (v) => v,
                  onChanged: (v) => setState(() => _defType = v),
                ),
                _LabeledDropdown<String?>(
                  label: tt(ref, 'txn.defaultCategory'),
                  value: _defTag,
                  items: [null, ...allTags.map((t) => t.name)],
                  labelOf: (v) => v ?? '…',
                  onChanged: (v) => setState(() => _defTag = v),
                ),
                if (canTransfer) ...[
                  _LabeledDropdown<String>(
                    label: tt(ref, 'txn.defaultFromAccount'),
                    value: accounts.any((a) => a.id == _defFromAcct) ? _defFromAcct : accounts.first.id,
                    items: accounts.map((a) => a.id).toList(),
                    labelOf: (id) => accounts.firstWhere((a) => a.id == id).name,
                    onChanged: (v) => setState(() => _defFromAcct = v),
                  ),
                  _LabeledDropdown<String?>(
                    label: tt(ref, 'txn.defaultToAccount'),
                    value: _defToAcct,
                    items: [null, ...accounts.map((a) => a.id)],
                    labelOf: (id) => id == null ? '…' : accounts.firstWhere((a) => a.id == id).name,
                    onChanged: (v) => setState(() => _defToAcct = v),
                  ),
                ],
              ],
            ),
            if (rows.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(tt(ref, 'txn.preview'), style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: _headers.map((h) => DataColumn(label: Text(h))).toList(),
                  rows: rows
                      .take(4)
                      .map((row) => DataRow(
                            cells: row.map((c) => DataCell(Text(c))).toList(),
                          ))
                      .toList(),
                ),
              ),
            ],
            if (_resultCount != null) ...[
              const SizedBox(height: 12),
              Text(tt(ref, 'txn.importedN', n: _resultCount!),
                  style: theme.textTheme.bodyMedium?.copyWith(color: Colors.green)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: (_colAmt == _skip || _importing)
                  ? null
                  : () => _handleImport(allTags, accounts, canTransfer),
              child: Text(_importing ? tt(ref, 'txn.importing') : tt(ref, 'txn.importNRows', n: rows.length)),
            ),
          ],
        ],
      ),
    );
  }
}

class _ColSelect extends StatelessWidget {
  final String label;
  final String value;
  final List<String> headers;
  final ValueChanged<String> onChanged;
  const _ColSelect({
    required this.label,
    required this.value,
    required this.headers,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: DropdownButtonFormField<String>(
        initialValue: headers.contains(value) ? value : _skip,
        decoration: InputDecoration(labelText: label, isDense: true),
        items: [
          DropdownMenuItem(value: _skip, child: Text(_SkipLabel.of(context))),
          ...headers.map((h) => DropdownMenuItem(value: h, child: Text(h, overflow: TextOverflow.ellipsis))),
        ],
        onChanged: (v) => onChanged(v ?? _skip),
      ),
    );
  }
}

class _SkipLabel {
  static String of(BuildContext context) => '—';
}

class _LabeledDropdown<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;
  const _LabeledDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        decoration: InputDecoration(labelText: label, isDense: true),
        items: items
            .map((v) => DropdownMenuItem(value: v, child: Text(labelOf(v), overflow: TextOverflow.ellipsis)))
            .toList(),
        onChanged: (v) {
          if (v != null || items.contains(null)) onChanged(v as T);
        },
      ),
    );
  }
}

extension _FirstOrNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
