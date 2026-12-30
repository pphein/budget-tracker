import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/tag.dart';
import '../../models/transaction_type.dart';
import '../../providers/budget_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../utils/tag_colors.dart';

/// Local strings for this screen only — see CLAUDE conventions: don't touch
/// the shared lib/i18n/strings.dart while other batches edit it concurrently.
const Map<String, Map<String, String>> _strings = {
  'en': {
    'title': 'Budget Limits',
    'subtitle': 'Leave blank to remove a limit',
    'noLimit': 'No limit',
    'empty': 'No expense categories found.',
  },
  'my': {
    'title': 'လစဉ်ဘတ်ဂျက်သတ်မှတ်ချက်',
    'subtitle': 'ဘတ်ဂျက်ဖယ်ရှားရန် အလွတ်ထားပါ',
    'noLimit': 'ကန့်သတ်မထားပါ',
    'empty': 'အသုံးစရိတ်အမျိုးအစား မတွေ့ပါ။',
  },
};

String _l(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _strings[lang]?[key] ?? _strings['en']![key]!;
}

/// Set/edit/delete a monthly spending cap per expense tag — Flutter port of
/// BudgetLimitsModal.js, backed by [budgetLimitsProvider].
class BudgetLimitsScreen extends ConsumerWidget {
  const BudgetLimitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tagsAsync = ref.watch(tagsProvider);
    final limitsAsync = ref.watch(budgetLimitsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_l(ref, 'title')),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(20),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _l(ref, 'subtitle'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
      ),
      body: tagsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (tags) {
          final expenseTags =
              tags.where((tg) => tg.type == TransactionType.expense).toList();
          return limitsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('$e')),
            data: (limits) {
              if (expenseTags.isEmpty) {
                return Center(
                  child: Text(
                    _l(ref, 'empty'),
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: Theme.of(context).colorScheme.outline),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: expenseTags.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final tag = expenseTags[i];
                  return _LimitRow(
                    tag: tag,
                    initialLimit: limits[tag.name],
                    noLimitHint: _l(ref, 'noLimit'),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _LimitRow extends ConsumerStatefulWidget {
  final Tag tag;
  final double? initialLimit;
  final String noLimitHint;

  const _LimitRow({
    required this.tag,
    required this.initialLimit,
    required this.noLimitHint,
  });

  @override
  ConsumerState<_LimitRow> createState() => _LimitRowState();
}

class _LimitRowState extends ConsumerState<_LimitRow> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _format(widget.initialLimit));
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  String _format(double? value) {
    if (value == null || value <= 0) return '';
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus) _commit();
  }

  Future<void> _commit() async {
    final raw = _controller.text.trim();
    final parsed = double.tryParse(raw);
    final limit = (parsed != null && parsed > 0) ? parsed : null;
    await ref.read(budgetLimitsProvider.notifier).setLimit(widget.tag.name, limit);
    if (!mounted) return;
    _controller.text = _format(limit);
  }

  @override
  void didUpdateWidget(covariant _LimitRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && oldWidget.initialLimit != widget.initialLimit) {
      _controller.text = _format(widget.initialLimit);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: colorForTagIndex(widget.tag.colorIndex),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(widget.tag.name, overflow: TextOverflow.ellipsis),
            ),
            SizedBox(
              width: 120,
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                textAlign: TextAlign.right,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: widget.noLimitHint,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => _commit(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
