import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/tag.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/budget_provider.dart';
import '../../providers/repo_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/transactions_provider.dart';
import '../../utils/envelopes.dart';
import '../../utils/tag_colors.dart';

/// Local strings for this screen only — see CLAUDE conventions: don't touch
/// the shared lib/i18n/strings.dart while other batches edit it concurrently.
const Map<String, Map<String, String>> _strings = {
  'en': {
    'title': 'Envelope Budgeting',
    'subtitle': "Allocate this month's income across categories",
    'income': 'Income this month',
    'leftToAllocate': 'Left to allocate',
    'notAllocated': 'Not allocated',
    'empty': 'No expense categories found.',
    'spent': 'Spent',
    'available': 'Available',
  },
  'my': {
    'title': 'အိတ်ဘတ်ဂျက်စနစ်',
    'subtitle': 'ယခုလဝင်ငွေကို အမျိုးအစားများအလိုက် ခွဲဝေသတ်မှတ်ပါ',
    'income': 'ယခုလဝင်ငွေ',
    'leftToAllocate': 'ခွဲဝေရန်ကျန်',
    'notAllocated': 'မသတ်မှတ်ရသေးပါ',
    'empty': 'အသုံးစရိတ်အမျိုးအစား မတွေ့ပါ။',
    'spent': 'သုံးပြီး',
    'available': 'လက်ကျန်',
  },
};

const List<String> _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

String _l(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _strings[lang]?[key] ?? _strings['en']![key]!;
}

String _monthKeyOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

/// Zero-based envelope budgeting for the selected month — Flutter port of
/// EnvelopeBudgetModal.js. Unspent/overspent amounts carry forward via
/// [computeEnvelopeBalances].
class EnvelopeBudgetScreen extends ConsumerStatefulWidget {
  const EnvelopeBudgetScreen({super.key});

  @override
  ConsumerState<EnvelopeBudgetScreen> createState() => _EnvelopeBudgetScreenState();
}

class _EnvelopeBudgetScreenState extends ConsumerState<EnvelopeBudgetScreen> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
  }

  @override
  Widget build(BuildContext context) {
    final monthKey = _monthKeyOf(_month);
    final tagsAsync = ref.watch(tagsProvider);
    final AsyncValue<List<Txn>> txnsAsync = ref.watch(transactionsProvider);
    final allocUpToAsync = ref.watch(envelopeAllocationsUpToProvider(monthKey));

    return Scaffold(
      appBar: AppBar(title: Text(_l(ref, 'title'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _shiftMonth(-1),
                ),
                Text(
                  '${_monthNames[_month.month - 1]} ${_month.year}',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _shiftMonth(1),
                ),
              ],
            ),
          ),
          Text(
            _l(ref, 'subtitle'),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.outline),
          ),
          const Divider(height: 16),
          Expanded(
            child: _buildBody(context, monthKey, tagsAsync, txnsAsync, allocUpToAsync),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    String monthKey,
    AsyncValue<List<Tag>> tagsAsync,
    AsyncValue<List<Txn>> txnsAsync,
    AsyncValue<Map<String, Map<String, double>>> allocUpToAsync,
  ) {
    if (tagsAsync.isLoading || txnsAsync.isLoading || allocUpToAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = tagsAsync.error ?? txnsAsync.error ?? allocUpToAsync.error;
    if (error != null) {
      return Center(child: Text('$error'));
    }

    final tags = tagsAsync.requireValue;
    final txns = txnsAsync.requireValue;
    final allocByMonth = allocUpToAsync.requireValue;

    final expenseTags =
        tags.where((tg) => tg.type == TransactionType.expense).toList();

    final balances = computeEnvelopeBalances(
      monthKey: monthKey,
      transactions: txns,
      allocationsByMonth: allocByMonth,
    );

    final income = txns.fold<double>(0, (sum, t) {
      if (t.isDeleted) return sum;
      if (t.type != TransactionType.income) return sum;
      if (!t.date.startsWith(monthKey)) return sum;
      return sum + t.amount;
    });

    final totalAllocated = expenseTags.fold<double>(
      0,
      (sum, tag) => sum + (balances[tag.name]?.allocation ?? 0),
    );
    final leftToAllocate = income - totalAllocated;

    final fmt = NumberFormat.decimalPattern();
    final scheme = Theme.of(context).colorScheme;
    final leftColor = leftToAllocate == 0
        ? Colors.green
        : leftToAllocate < 0
            ? scheme.error
            : Colors.orange;

    return Column(
      children: [
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_l(ref, 'income'), style: Theme.of(context).textTheme.bodySmall),
                    Text('${fmt.format(income.round())} MMK'),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_l(ref, 'leftToAllocate'), style: Theme.of(context).textTheme.bodySmall),
                    Text(
                      '${fmt.format(leftToAllocate.round())} MMK',
                      style: TextStyle(color: leftColor, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: expenseTags.isEmpty
              ? Center(
                  child: Text(
                    _l(ref, 'empty'),
                    style: TextStyle(color: scheme.outline),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: expenseTags.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final tag = expenseTags[i];
                    final balance = balances[tag.name];
                    return _EnvelopeRow(
                      tag: tag,
                      monthKey: monthKey,
                      allocation: balance?.allocation ?? 0,
                      spent: balance?.spent ?? 0,
                      available: balance?.available ?? 0,
                      notAllocatedHint: _l(ref, 'notAllocated'),
                      spentLabel: _l(ref, 'spent'),
                      availableLabel: _l(ref, 'available'),
                      onSaved: () {
                        ref.invalidate(envelopeAllocationsUpToProvider(monthKey));
                        ref.invalidate(envelopeAllocationsProvider(monthKey));
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _EnvelopeRow extends ConsumerStatefulWidget {
  final Tag tag;
  final String monthKey;
  final double allocation;
  final double spent;
  final double available;
  final String notAllocatedHint;
  final String spentLabel;
  final String availableLabel;
  final VoidCallback onSaved;

  const _EnvelopeRow({
    required this.tag,
    required this.monthKey,
    required this.allocation,
    required this.spent,
    required this.available,
    required this.notAllocatedHint,
    required this.spentLabel,
    required this.availableLabel,
    required this.onSaved,
  });

  @override
  ConsumerState<_EnvelopeRow> createState() => _EnvelopeRowState();
}

class _EnvelopeRowState extends ConsumerState<_EnvelopeRow> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _format(widget.allocation));
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  String _format(double value) {
    if (value <= 0) return '';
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
    final amount = (parsed != null && parsed > 0) ? parsed : 0.0;
    await ref
        .read(budgetRepositoryProvider)
        .setAllocation(widget.monthKey, widget.tag.name, amount);
    if (!mounted) return;
    _controller.text = _format(amount);
    widget.onSaved();
  }

  @override
  void didUpdateWidget(covariant _EnvelopeRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus &&
        (oldWidget.allocation != widget.allocation ||
            oldWidget.monthKey != widget.monthKey)) {
      _controller.text = _format(widget.allocation);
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
    final fmt = NumberFormat.decimalPattern();
    final scheme = Theme.of(context).colorScheme;
    final availableColor = widget.available < 0 ? scheme.error : Colors.green;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                      hintText: widget.notAllocatedHint,
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _commit(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${widget.spentLabel}: ${fmt.format(widget.spent.round())}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  '${widget.availableLabel}: ${fmt.format(widget.available.round())}',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: availableColor, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
