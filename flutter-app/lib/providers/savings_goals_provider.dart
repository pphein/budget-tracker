import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/savings_goal.dart';
import 'repo_providers.dart';

class SavingsGoalsNotifier extends AsyncNotifier<List<SavingsGoal>> {
  @override
  Future<List<SavingsGoal>> build() => ref.read(savingsGoalsRepositoryProvider).getAll();

  Future<void> reload() async {
    state = AsyncValue.data(await ref.read(savingsGoalsRepositoryProvider).getAll());
  }

  Future<void> add(SavingsGoal goal) async {
    await ref.read(savingsGoalsRepositoryProvider).add(goal);
    await reload();
  }

  Future<void> delete(int id) async {
    await ref.read(savingsGoalsRepositoryProvider).delete(id);
    await reload();
  }
}

final savingsGoalsProvider =
    AsyncNotifierProvider<SavingsGoalsNotifier, List<SavingsGoal>>(SavingsGoalsNotifier.new);
