import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'repo_providers.dart';

class BudgetLimitsNotifier extends AsyncNotifier<Map<String, double>> {
  @override
  Future<Map<String, double>> build() => ref.read(budgetRepositoryProvider).getLimits();

  Future<void> setLimit(String tagName, double? limit) async {
    await ref.read(budgetRepositoryProvider).setLimit(tagName, limit);
    state = AsyncValue.data(await ref.read(budgetRepositoryProvider).getLimits());
  }
}

final budgetLimitsProvider =
    AsyncNotifierProvider<BudgetLimitsNotifier, Map<String, double>>(BudgetLimitsNotifier.new);

/// Envelope allocations for a specific month key ("YYYY-MM").
final envelopeAllocationsProvider =
    FutureProvider.family<Map<String, double>, String>((ref, monthKey) {
  return ref.read(budgetRepositoryProvider).getAllocations(monthKey);
});

final envelopeAllocationsUpToProvider =
    FutureProvider.family<Map<String, Map<String, double>>, String>((ref, monthKey) {
  return ref.read(budgetRepositoryProvider).getAllocationsUpTo(monthKey);
});
