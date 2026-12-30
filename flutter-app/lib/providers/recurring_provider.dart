import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/recurring_rule.dart';
import 'repo_providers.dart';
import 'transactions_provider.dart';

class RecurringNotifier extends AsyncNotifier<List<RecurringRule>> {
  @override
  Future<List<RecurringRule>> build() => ref.read(recurringRepositoryProvider).getAll();

  Future<void> reload() async {
    state = AsyncValue.data(await ref.read(recurringRepositoryProvider).getAll());
  }

  Future<void> add(RecurringRule rule) async {
    await ref.read(recurringRepositoryProvider).add(rule);
    await reload();
  }

  Future<void> edit(RecurringRule rule) async {
    await ref.read(recurringRepositoryProvider).edit(rule);
    await reload();
  }

  Future<void> setActive(int id, bool active) async {
    await ref.read(recurringRepositoryProvider).setActive(id, active);
    await reload();
  }

  Future<void> delete(int id) async {
    await ref.read(recurringRepositoryProvider).delete(id);
    await reload();
  }

  /// Materializes any due rules into real transactions. Call once per
  /// unlock/app-resume.
  Future<void> processDue() async {
    final created = await ref.read(recurringRepositoryProvider).processDue();
    if (created > 0) {
      await ref.read(transactionsProvider.notifier).reload();
    }
    await reload();
  }
}

final recurringProvider =
    AsyncNotifierProvider<RecurringNotifier, List<RecurringRule>>(RecurringNotifier.new);
