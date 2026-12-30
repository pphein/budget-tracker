import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../i18n/t.dart';
import '../../utils/backup.dart';
import '../../widgets/common/toast.dart';
import 'backup_data.dart';
import 'backup_strings.dart';

const int _kMinPasswordLength = 6;

enum _Step { enter, confirm, ready }

/// Full-data backup export: password → confirm → encrypt → save/share.
/// Mirrors the original app's BackupExportModal.js, minus transactions-only
/// scope — this exports everything (see backup_data.dart).
class BackupExportScreen extends ConsumerStatefulWidget {
  const BackupExportScreen({super.key});

  @override
  ConsumerState<BackupExportScreen> createState() => _BackupExportScreenState();
}

class _BackupExportScreenState extends ConsumerState<BackupExportScreen> {
  _Step _step = _Step.enter;
  String _password = '';
  final _controller = TextEditingController();
  bool _showPw = false;
  String _error = '';
  bool _busy = false;
  String? _envelopeJson;
  String? _fileName;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _filename {
    final d = DateTime.now();
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return 'budget-tracker-backup-$y-$m-$day.json';
  }

  void _continue() {
    if (_controller.text.length < _kMinPasswordLength) {
      setState(() => _error = bt(ref, 'export.tooShort'));
      return;
    }
    setState(() {
      _password = _controller.text;
      _controller.clear();
      _error = '';
      _step = _Step.confirm;
    });
  }

  Future<void> _confirm() async {
    if (_controller.text != _password) {
      setState(() {
        _error = bt(ref, 'export.mismatch');
        _controller.clear();
        _password = '';
        _step = _Step.enter;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final payload = await collectBackupData(ref);
      final envelope = buildBackupEnvelope(_password, payload);
      setState(() {
        _envelopeJson = envelope;
        _fileName = _filename;
        _step = _Step.ready;
        _busy = false;
      });
    } catch (_) {
      setState(() {
        _error = bt(ref, 'export.failed');
        _busy = false;
      });
    }
  }

  Future<void> _save() async {
    final bytes = utf8.encode(_envelopeJson!);
    try {
      final path = await FilePicker.platform.saveFile(
        fileName: _fileName,
        type: FileType.custom,
        allowedExtensions: const ['json'],
        bytes: bytes,
      );
      if (!mounted) return;
      if (path == null) {
        showToast(context, bt(ref, 'export.cancelled'));
      } else {
        showToast(context, bt(ref, 'export.saved'));
      }
    } catch (_) {
      if (!mounted) return;
      showToast(context, bt(ref, 'export.failed'), isError: true);
    }
  }

  Future<void> _share() async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${_fileName!}');
      await file.writeAsString(_envelopeJson!);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/json')],
        subject: 'Budget Tracker backup',
      );
    } catch (_) {
      // user cancelled the share sheet, or sharing isn't supported here —
      // not worth surfacing as an error.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(bt(ref, 'export.title'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _step == _Step.ready ? _buildReady(context) : _buildForm(context),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.lock_outline, size: 40, color: theme.colorScheme.outline),
        const SizedBox(height: 12),
        Text(
          _step == _Step.enter ? bt(ref, 'export.chooseDesc') : bt(ref, 'export.confirmDesc'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _controller,
          autofocus: true,
          obscureText: !_showPw,
          onChanged: (_) => setState(() => _error = ''),
          onSubmitted: (_) => _step == _Step.enter ? _continue() : _confirm(),
          decoration: InputDecoration(
            hintText: _step == _Step.enter
                ? bt(ref, 'export.passwordHint')
                : bt(ref, 'export.confirmHint'),
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(_showPw ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _showPw = !_showPw),
            ),
          ),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(_error, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy || _controller.text.isEmpty
              ? null
              : (_step == _Step.enter ? _continue : _confirm),
          child: Text(_busy
              ? bt(ref, 'export.encrypting')
              : (_step == _Step.enter ? bt(ref, 'export.continueBtn') : bt(ref, 'export.encryptBtn'))),
        ),
      ],
    );
  }

  Widget _buildReady(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.check_circle_outline, size: 40, color: theme.colorScheme.primary),
        const SizedBox(height: 12),
        Text(bt(ref, 'export.ready'), textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.download),
          label: Text(bt(ref, 'export.save')),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _share,
          icon: const Icon(Icons.share),
          label: Text(bt(ref, 'export.share')),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t(ref, 'common.done')),
        ),
      ],
    );
  }
}
