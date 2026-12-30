import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/reminder.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/settings_provider.dart';

/// Local i18n for this screen only — keys below are not yet in
/// lib/i18n/strings.dart (shared file owned by another batch).
const Map<String, Map<String, String>> _kStrings = {
  'en': {
    'title': 'Bill Reminders',
    'newReminder': 'New Reminder',
    'namePlaceholder': 'Bill name (e.g. Rent)',
    'dueDate': 'Due date',
    'amountOptional': 'Amount (optional)',
    'notesOptional': 'Notes (optional)',
    'addReminder': 'Add Reminder',
    'overdue': 'Overdue',
    'upcoming': 'Upcoming',
    'noneActive': 'No active reminders.',
    'markDone': 'Done',
    'selectDate': 'Select date',
  },
  'my': {
    'title': 'ငွေတောင်းခံ သတိပေးချက်များ',
    'newReminder': 'သတိပေးချက် အသစ်',
    'namePlaceholder': 'အမည် (ဥပမာ - အိမ်ခန်းငှားခ)',
    'dueDate': 'သတ်မှတ်ရက်',
    'amountOptional': 'ပမာဏ (ရွေးချယ်ခွင့်)',
    'notesOptional': 'မှတ်ချက် (ရွေးချယ်ခွင့်)',
    'addReminder': 'သတိပေးချက် ထည့်ရန်',
    'overdue': 'ကျော်လွန်ပြီး',
    'upcoming': 'လာမည့်',
    'noneActive': 'သတိပေးချက် မရှိသေးပါ။',
    'markDone': 'ပြီးပြီ',
    'selectDate': 'ရက်စွဲရွေးရန်',
  },
};

String _rt(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _kStrings[lang]?[key] ?? _kStrings['en']![key] ?? key;
}

class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remindersAsync = ref.watch(remindersProvider);

    return Scaffold(
      appBar: AppBar(title: Text(_rt(ref, 'title'))),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddSheet(context, ref),
        child: const Icon(Icons.add),
      ),
      body: remindersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (reminders) {
          final active = reminders.where((r) => !r.dismissed).toList()
            ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
          final overdue = active.where((r) => r.isOverdue).toList();
          final upcoming = active.where((r) => !r.isOverdue).toList();

          if (active.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.notifications_none,
                      size: 48, color: Theme.of(context).colorScheme.outline),
                  const SizedBox(height: 8),
                  Text(_rt(ref, 'noneActive'),
                      style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
            children: [
              if (overdue.isNotEmpty) ...[
                _SectionLabel(text: _rt(ref, 'overdue'), color: Theme.of(context).colorScheme.error),
                ...overdue.map((r) => _ReminderTile(reminder: r, overdue: true)),
                const SizedBox(height: 12),
              ],
              if (upcoming.isNotEmpty) ...[
                _SectionLabel(text: _rt(ref, 'upcoming')),
                ...upcoming.map((r) => _ReminderTile(reminder: r, overdue: false)),
              ],
            ],
          );
        },
      ),
    );
  }

  void _showAddSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _AddReminderSheet(),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final Color? color;
  const _SectionLabel({required this.text, this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
      ),
    );
  }
}

class _ReminderTile extends ConsumerWidget {
  final Reminder reminder;
  final bool overdue;
  const _ReminderTile({required this.reminder, required this.overdue});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final fmt = NumberFormat.decimalPattern();
    final date = DateTime.tryParse(reminder.dueDate);
    final dateLabel = date == null
        ? reminder.dueDate
        : DateFormat.yMMMd().format(date);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: overdue ? scheme.errorContainer.withValues(alpha: 0.4) : null,
      child: ListTile(
        title: Text(
          reminder.name,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: overdue ? scheme.error : null,
          ),
        ),
        subtitle: Text(
          [
            dateLabel,
            if (reminder.amount != null) '${fmt.format(reminder.amount)} MMK',
            if (reminder.notes != null && reminder.notes!.isNotEmpty) reminder.notes!,
          ].join(' · '),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Web dismisses/deletes immediately on tap, no confirm/toast
            // (RemindersModal.js).
            TextButton(
              onPressed: () =>
                  ref.read(remindersProvider.notifier).setDismissed(reminder.id!, true),
              child: Text(_rt(ref, 'markDone')),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              color: scheme.error,
              onPressed: () => ref.read(remindersProvider.notifier).delete(reminder.id!),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddReminderSheet extends ConsumerStatefulWidget {
  const _AddReminderSheet();

  @override
  ConsumerState<_AddReminderSheet> createState() => _AddReminderSheetState();
}

class _AddReminderSheetState extends ConsumerState<_AddReminderSheet> {
  final _nameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  DateTime? _dueDate;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  bool get _canSave => _nameCtrl.text.trim().isNotEmpty && _dueDate != null;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _save() async {
    if (!_canSave) return;
    final amount = double.tryParse(_amountCtrl.text.trim());
    final reminder = Reminder(
      name: _nameCtrl.text.trim(),
      dueDate: DateFormat('yyyy-MM-dd').format(_dueDate!),
      amount: amount,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
    );
    await ref.read(remindersProvider.notifier).add(reminder);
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
            Text(_rt(ref, 'newReminder'),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(labelText: _rt(ref, 'namePlaceholder')),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: InputDecoration(labelText: _rt(ref, 'dueDate')),
                      child: Text(
                        _dueDate == null
                            ? _rt(ref, 'selectDate')
                            : DateFormat.yMMMd().format(_dueDate!),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration:
                        InputDecoration(labelText: _rt(ref, 'amountOptional')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              decoration: InputDecoration(labelText: _rt(ref, 'notesOptional')),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _canSave ? _save : null,
              icon: const Icon(Icons.add),
              label: Text(_rt(ref, 'addReminder')),
            ),
          ],
        ),
      ),
    );
  }
}
