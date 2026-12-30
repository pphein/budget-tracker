import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/t.dart';
import '../../utils/backup.dart';
import '../../widgets/common/confirm_dialog.dart';
import 'backup_data.dart';
import 'backup_strings.dart';

enum _Step { pick, password, done }

/// Full-data backup restore: pick file → password → confirm (destructive!) →
/// replace all local data. Mirrors the original app's BackupRestoreModal.js.
class BackupRestoreScreen extends ConsumerStatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  ConsumerState<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends ConsumerState<BackupRestoreScreen> {
  _Step _step = _Step.pick;
  String? _envelopeJson;
  String _fileName = '';
  final _passwordController = TextEditingController();
  bool _showPw = false;
  String _error = '';
  bool _busy = false;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    setState(() => _error = '');
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    try {
      final bytes = file.bytes;
      final text = bytes != null
          ? utf8.decode(bytes)
          : await File(file.path!).readAsString();
      final map = jsonDecode(text);
      if (map is! Map || map['app'] != kBackupApp) {
        setState(() => _error = bt(ref, 'restore.invalidFile'));
        return;
      }
      setState(() {
        _envelopeJson = text;
        _fileName = file.name;
        _step = _Step.password;
      });
    } catch (_) {
      setState(() => _error = bt(ref, 'restore.invalidFile'));
    }
  }

  Future<void> _confirmAndRestore() async {
    final ok = await showConfirmDialog(
      context,
      title: bt(ref, 'restore.confirmTitle'),
      message: bt(ref, 'restore.confirmBody'),
      confirmLabel: bt(ref, 'restore.confirmAction'),
      cancelLabel: t(ref, 'common.cancel'),
      danger: true,
    );
    if (!ok) return;
    await _restore();
  }

  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final data = restoreBackupEnvelope(_passwordController.text, _envelopeJson!);
      await restoreBackupData(ref, data);
      if (!mounted) return;
      setState(() {
        _step = _Step.done;
        _busy = false;
      });
    } on BackupDecryptException {
      setState(() {
        _error = bt(ref, 'restore.wrongPassword');
        _busy = false;
      });
    } catch (_) {
      setState(() {
        _error = bt(ref, 'restore.failed');
        _busy = false;
        _step = _Step.pick;
        _envelopeJson = null;
        _fileName = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(bt(ref, 'restore.title'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: switch (_step) {
            _Step.pick => _buildPick(context),
            _Step.password => _buildPassword(context),
            _Step.done => _buildDone(context),
          },
        ),
      ),
    );
  }

  Widget _buildPick(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: _pickFile,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 36),
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outlineVariant, width: 2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Icon(Icons.upload_file, size: 36, color: theme.colorScheme.outline),
                const SizedBox(height: 10),
                Text(bt(ref, 'restore.pickPrompt'), style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(_error, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
        ],
      ],
    );
  }

  Widget _buildPassword(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${bt(ref, 'restore.passwordPrompt')}\n$_fileName',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _passwordController,
          autofocus: true,
          obscureText: !_showPw,
          onChanged: (_) => setState(() => _error = ''),
          decoration: InputDecoration(
            hintText: bt(ref, 'export.passwordHint'),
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
          onPressed: _busy || _passwordController.text.isEmpty ? null : _confirmAndRestore,
          child: Text(_busy ? bt(ref, 'restore.restoring') : bt(ref, 'restore.continueBtn')),
        ),
      ],
    );
  }

  Widget _buildDone(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.check_circle_outline, size: 40, color: theme.colorScheme.primary),
        const SizedBox(height: 12),
        Text(bt(ref, 'restore.done'), textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        Text(bt(ref, 'restore.doneHint'), textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t(ref, 'common.done')),
        ),
      ],
    );
  }
}
