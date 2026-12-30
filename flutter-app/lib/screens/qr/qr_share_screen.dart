import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../i18n/t.dart';
import '../../providers/accounts_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/tags_provider.dart';
import '../../utils/qr_share.dart';
import 'qr_strings.dart';

/// Encodes a payload into a QR code, with a "copy as text" fallback for
/// payloads too large to encode — mirrors the original app's
/// QRShareModal.js, which is likewise a single reusable component for both
/// the config-share screen (default; no constructor args) and the
/// transactions-share flow (pass [payload]/[title]/[description]).
class QrShareScreen extends ConsumerStatefulWidget {
  final Map<String, Object?>? payload;
  final String? title;
  final String? description;

  const QrShareScreen({super.key, this.payload, this.title, this.description});

  @override
  ConsumerState<QrShareScreen> createState() => _QrShareScreenState();
}

class _QrShareScreenState extends ConsumerState<QrShareScreen> {
  bool _copied = false;

  Future<void> _copy(String json) async {
    await Clipboard.setData(ClipboardData(text: json));
    setState(() => _copied = true);
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final fixedPayload = widget.payload;

    Widget body;
    if (fixedPayload != null) {
      body = _buildContent(context, fixedPayload);
    } else {
      final tags = ref.watch(tagsProvider);
      final accounts = ref.watch(accountsProvider);
      final limits = ref.watch(budgetLimitsProvider);
      body = tags.isLoading || accounts.isLoading || limits.isLoading
          ? const Center(child: CircularProgressIndicator())
          : tags.hasError || accounts.hasError || limits.hasError
              ? Center(child: Text(qt(ref, 'share.buildError')))
              : _buildContent(
                  context,
                  buildConfigPayload(
                    tags: tags.value ?? const [],
                    accounts: accounts.value ?? const [],
                    budgetLimits: limits.value ?? const {},
                  ),
                );
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? t(ref, 'qr.shareTitle'))),
      body: SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: body)),
    );
  }

  Widget _buildContent(BuildContext context, Map<String, Object?> payload) {
    final theme = Theme.of(context);
    final json = encodePayload(payload);
    final tooLarge = !fitsInQr(payload);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.description ?? t(ref, 'qr.shareDesc'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        if (tooLarge)
          Text(
            t(ref, 'qr.tooLarge'),
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.colorScheme.tertiary),
          )
        else
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: QrImageView(
                data: json,
                version: QrVersions.auto,
                size: 240,
                backgroundColor: Colors.white,
              ),
            ),
          ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () => _copy(json),
          icon: const Icon(Icons.copy_all_outlined),
          label: Text(_copied ? t(ref, 'qr.copied') : t(ref, 'qr.copyAsText')),
        ),
      ],
    );
  }
}
