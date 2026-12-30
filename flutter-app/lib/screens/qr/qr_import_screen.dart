import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../i18n/t.dart';
import '../../utils/qr_share.dart';
import '../../widgets/common/toast.dart';
import 'qr_apply.dart';
import 'qr_scanner_screen.dart';
import 'qr_strings.dart';

final _intFmt = NumberFormat.decimalPattern();

/// Paste-text (or scan) import of either a "setup" payload (categories,
/// accounts, budget limits) or a "transactions" payload — mirrors the
/// original app's QRImportModal.js, including its live preview: as soon as
/// the pasted/scanned text parses as a `kind: 'txns'` payload, a preview
/// table of the first 5 rows appears and the description/button text swap
/// to the transactions-specific wording.
class QrImportScreen extends ConsumerStatefulWidget {
  const QrImportScreen({super.key});

  @override
  ConsumerState<QrImportScreen> createState() => _QrImportScreenState();
}

class _QrImportScreenState extends ConsumerState<QrImportScreen> {
  final _controller = TextEditingController();
  String _error = '';
  bool _busy = false;
  List<Map<String, Object?>>? _txnPreview; // non-null once a txns payload is detected

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTextChange(String value) {
    setState(() {
      _error = '';
      _txnPreview = _parseTxnPreview(value);
    });
  }

  List<Map<String, Object?>>? _parseTxnPreview(String value) {
    if (value.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(value.trim());
      if (decoded is! Map) return null;
      if (decoded['kind'] != 'txns' || decoded['tx'] is! List) return null;
      return (decoded['tx'] as List).whereType<Map>().map((m) => m.map((k, v) => MapEntry(k as String, v as Object?))).toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> _openScanner() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (result != null && mounted) {
      _controller.text = result;
      _handleTextChange(result);
    }
  }

  Future<void> _import() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) throw const FormatException('not a map');
      final payload = decoded.map((k, v) => MapEntry(k as String, v as Object?));

      if (isTxnPayload(payload)) {
        await applyTxnPayload(ref, payload);
        if (!mounted) return;
        showToast(context, qt(ref, 'import.success'));
        Navigator.of(context).pop();
        return;
      }

      final result = await applyConfigPayload(ref, payload);
      if (!mounted) return;
      showToast(
        context,
        result.total == 0 ? qt(ref, 'import.nothingNew') : qt(ref, 'import.success'),
      );
      Navigator.of(context).pop();
    } catch (_) {
      setState(() {
        _error = qt(ref, _txnPreview != null ? 'import.invalidTxns' : 'import.invalid');
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _txnPreview;
    final count = preview?.length ?? 0;
    final s = count == 1 ? '' : 's';

    return Scaffold(
      appBar: AppBar(title: Text(t(ref, 'qr.importTitle'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(preview != null ? qt(ref, 'import.txnsDesc') : t(ref, 'qr.importDesc'),
                  style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _openScanner,
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(t(ref, 'qr.scanButton')),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _controller,
                maxLines: 6,
                onChanged: _handleTextChange,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: InputDecoration(
                  hintText: t(ref, 'qr.importPlaceholder'),
                  border: const OutlineInputBorder(),
                ),
              ),
              if (preview != null) ...[
                const SizedBox(height: 16),
                Text(
                  qt(ref, 'import.preview', {'count': '$count', 's': s}),
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowHeight: 32,
                    dataRowMinHeight: 28,
                    dataRowMaxHeight: 32,
                    columns: const [
                      DataColumn(label: Text('Category', style: TextStyle(fontSize: 12))),
                      DataColumn(label: Text('Amount', style: TextStyle(fontSize: 12)), numeric: true),
                      DataColumn(label: Text('Date', style: TextStyle(fontSize: 12))),
                    ],
                    rows: [
                      for (final row in preview.take(5))
                        DataRow(cells: [
                          DataCell(Text('${row['g']}', style: const TextStyle(fontSize: 12))),
                          DataCell(Text(_intFmt.format(row['a']), style: const TextStyle(fontSize: 12))),
                          DataCell(Text('${row['d']}', style: const TextStyle(fontSize: 12))),
                        ]),
                    ],
                  ),
                ),
                if (count > 5)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      qt(ref, 'import.andMore', {'count': '${count - 5}'}),
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
              ],
              if (_error.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(_error, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy || _controller.text.trim().isEmpty ? null : _import,
                child: Text(_busy
                    ? qt(ref, 'import.importing')
                    : preview != null
                        ? qt(ref, 'import.importCount', {'count': '$count', 's': s})
                        : t(ref, 'qr.import')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
