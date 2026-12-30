import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/transaction.dart';
import 'repo_providers.dart';

class TransactionsNotifier extends AsyncNotifier<List<Txn>> {
  @override
  Future<List<Txn>> build() => ref.read(transactionsRepositoryProvider).getAll();

  Future<void> reload() async {
    state = const AsyncValue.loading();
    state = AsyncValue.data(await ref.read(transactionsRepositoryProvider).getAll());
  }

  Future<Txn> add(Txn txn) async {
    final saved = await ref.read(transactionsRepositoryProvider).add(txn);
    await reload();
    return saved;
  }

  Future<void> edit(int id, Txn updated) async {
    await ref.read(transactionsRepositoryProvider).edit(id, updated);
    await reload();
  }

  Future<void> softDelete(int id) async {
    await ref.read(transactionsRepositoryProvider).softDelete(id);
    await reload();
  }

  Future<void> restore(int id) async {
    await ref.read(transactionsRepositoryProvider).restore(id);
    await reload();
  }

  Future<void> permanentlyDelete(int id) async {
    await ref.read(transactionsRepositoryProvider).permanentlyDelete(id);
    await reload();
  }

  Future<void> setCleared(int id, bool cleared) async {
    await ref.read(transactionsRepositoryProvider).setCleared(id, cleared);
    await reload();
  }
}

final transactionsProvider =
    AsyncNotifierProvider<TransactionsNotifier, List<Txn>>(TransactionsNotifier.new);

final trashedTransactionsProvider = FutureProvider((ref) {
  // Depend on transactionsProvider so trash refreshes after any mutation.
  ref.watch(transactionsProvider);
  return ref.read(transactionsRepositoryProvider).getTrashed();
});
