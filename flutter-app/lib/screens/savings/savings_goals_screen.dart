import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/savings_goal.dart';
import '../../models/transaction.dart';
import '../../models/transaction_type.dart';
import '../../providers/savings_goals_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/transactions_provider.dart';

/// Local i18n for this screen only — keys below are not yet in
/// lib/i18n/strings.dart (shared file owned by another batch).
const Map<String, Map<String, String>> _kStrings = {
  'en': {
    'title': 'Savings Goals',
    'newGoal': 'New Goal',
    'namePlaceholder': 'Goal name (e.g. Emergency Fund)',
    'targetPlaceholder': 'Target amount (MMK)',
    'countFrom': 'Count from',
    'deadline': 'Deadline',
    'addGoal': 'Add Goal',
    'noGoals': 'No goals yet.',
    'by': 'By',
    'selectDate': 'Optional',
  },
  'my': {
    'title': 'စုဆောင်းငွေ ပန်းတိုင်များ',
    'newGoal': 'ပန်းတိုင် အသစ်',
    'namePlaceholder': 'ပန်းတိုင်အမည် (ဥပမာ - အရေးပေါ်ရန်ပုံငွေ)',
    'targetPlaceholder': 'ပစ်မှတ်ပမာဏ (MMK)',
    'countFrom': 'တွက်ချက်မည့်ရက်',
    'deadline': 'နောက်ဆုံးရက်',
    'addGoal': 'ပန်းတိုင် ထည့်ရန်',
    'noGoals': 'ပန်းတိုင် မရှိသေးပါ။',
    'by': 'မှ',
    'selectDate': 'ရွေးချယ်ခွင့်',
  },
};

String _rt(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _kStrings[lang]?[key] ?? _kStrings['en']![key] ?? key;
}

/// Mirrors SavingsGoals.js's computeCurrent(): net (income - expense) of all
/// transactions on/after the goal's startDate (or all-time if unset).
/// Goals aren't tagged to specific transactions in this app — progress is a
/// simple net-savings-since-date proxy, same as the React original.
double computeSavingsGoalCurrent(SavingsGoal goal, List<Txn> transactions) {
  final from = goal.startDate != null
      ? DateTime.tryParse(goal.startDate!) ?? DateTime(1970)
      : DateTime(1970);
  double total = 0;
  for (final t in transactions) {
    final d = DateTime.tryParse(t.date);
    if (d == null || d.isBefore(from)) continue;
    if (t.type == TransactionType.income) total += t.amount;
    if (t.type == TransactionType.expense) total -= t.amount;
  }
  return total;
}

class SavingsGoalsScreen extends ConsumerWidget {
  const SavingsGoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(savingsGoalsProvider);
    final transactionsAsync = ref.watch(transactionsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(_rt(ref, 'title'))),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddSheet(context),
        child: const Icon(Icons.add),
      ),
      body: goalsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (goals) {
          if (goals.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.savings_outlined,
                      size: 48, color: Theme.of(context).colorScheme.outline),
                  const SizedBox(height: 8),
                  Text(_rt(ref, 'noGoals'),
                      style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            );
          }
          final transactions = transactionsAsync.valueOrNull ?? [];
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
            itemCount: goals.length,
            itemBuilder: (context, i) => _GoalCard(
              goal: goals[i],
              current: computeSavingsGoalCurrent(goals[i], transactions),
            ),
          );
        },
      ),
    );
  }

  void _showAddSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _AddGoalSheet(),
    );
  }
}

class _GoalCard extends ConsumerWidget {
  final SavingsGoal goal;
  final double current;
  const _GoalCard({required this.goal, required this.current});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final fmt = NumberFormat.decimalPattern();
    final clampedCurrent = current < 0 ? 0.0 : current;
    final pct = goal.targetAmount > 0
        ? (clampedCurrent / goal.targetAmount * 100).clamp(0, 100).toDouble()
        : 0.0;
    final done = pct >= 100;
    final deadline = goal.deadline == null ? null : DateTime.tryParse(goal.deadline!);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (done) ...[
                  const Icon(Icons.emoji_events, size: 18, color: Colors.amber),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: Text(
                    goal.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                // Web deletes immediately on tap, no confirm (SavingsGoalsModal.js).
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.delete_outline, color: scheme.error),
                  onPressed: goal.id == null
                      ? null
                      : () => ref.read(savingsGoalsProvider.notifier).delete(goal.id!),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: pct / 100,
                minHeight: 8,
                backgroundColor: scheme.surfaceContainerHighest,
                color: done ? Colors.amber : scheme.primary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${fmt.format(clampedCurrent)} / ${fmt.format(goal.targetAmount)} MMK',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  '${pct.toStringAsFixed(1)}%',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            if (deadline != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '${_rt(ref, 'by')} ${DateFormat.yMMMd().format(deadline)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AddGoalSheet extends ConsumerStatefulWidget {
  const _AddGoalSheet();

  @override
  ConsumerState<_AddGoalSheet> createState() => _AddGoalSheetState();
}

class _AddGoalSheetState extends ConsumerState<_AddGoalSheet> {
  final _nameCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  DateTime? _startDate;
  DateTime? _deadline;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  bool get _canSave =>
      _nameCtrl.text.trim().isNotEmpty &&
      double.tryParse(_targetCtrl.text.trim()) != null;

  Future<DateTime?> _pick(DateTime? initial) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
  }

  Future<void> _save() async {
    if (!_canSave) return;
    final goal = SavingsGoal(
      name: _nameCtrl.text.trim(),
      targetAmount: double.parse(_targetCtrl.text.trim()),
      startDate:
          _startDate == null ? null : DateFormat('yyyy-MM-dd').format(_startDate!),
      deadline:
          _deadline == null ? null : DateFormat('yyyy-MM-dd').format(_deadline!),
    );
    await ref.read(savingsGoalsProvider.notifier).add(goal);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_rt(ref, 'newGoal'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(labelText: _rt(ref, 'namePlaceholder')),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _targetCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: _rt(ref, 'targetPlaceholder')),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final picked = await _pick(_startDate);
                      if (picked != null) setState(() => _startDate = picked);
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(labelText: _rt(ref, 'countFrom')),
                      child: Text(
                        _startDate == null
                            ? _rt(ref, 'selectDate')
                            : DateFormat.yMMMd().format(_startDate!),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final picked = await _pick(_deadline);
                      if (picked != null) setState(() => _deadline = picked);
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(labelText: _rt(ref, 'deadline')),
                      child: Text(
                        _deadline == null
                            ? _rt(ref, 'selectDate')
                            : DateFormat.yMMMd().format(_deadline!),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _canSave ? _save : null,
              icon: const Icon(Icons.add),
              label: Text(_rt(ref, 'addGoal')),
            ),
          ],
        ),
      ),
    );
  }
}
