import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/reminder.dart';
import 'repo_providers.dart';

class RemindersNotifier extends AsyncNotifier<List<Reminder>> {
  @override
  Future<List<Reminder>> build() => ref.read(remindersRepositoryProvider).getAll();

  Future<void> reload() async {
    state = AsyncValue.data(await ref.read(remindersRepositoryProvider).getAll());
  }

  Future<void> add(Reminder reminder) async {
    await ref.read(remindersRepositoryProvider).add(reminder);
    await reload();
  }

  Future<void> setDismissed(int id, bool dismissed) async {
    await ref.read(remindersRepositoryProvider).setDismissed(id, dismissed);
    await reload();
  }

  Future<void> delete(int id) async {
    await ref.read(remindersRepositoryProvider).delete(id);
    await reload();
  }
}

final remindersProvider =
    AsyncNotifierProvider<RemindersNotifier, List<Reminder>>(RemindersNotifier.new);

final overdueRemindersProvider = Provider<List<Reminder>>((ref) {
  final reminders = ref.watch(remindersProvider).valueOrNull ?? [];
  return reminders.where((r) => r.isOverdue).toList();
});
