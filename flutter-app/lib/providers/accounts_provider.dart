import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/account.dart';
import 'repo_providers.dart';

class AccountsNotifier extends AsyncNotifier<List<Account>> {
  @override
  Future<List<Account>> build() => ref.read(accountsRepositoryProvider).getAll();

  Future<void> reload() async {
    state = AsyncValue.data(await ref.read(accountsRepositoryProvider).getAll());
  }

  Future<void> add(Account account) async {
    await ref.read(accountsRepositoryProvider).add(account);
    await reload();
  }

  Future<void> setArchived(String id, bool archived) async {
    await ref.read(accountsRepositoryProvider).setArchived(id, archived);
    await reload();
  }

  Future<bool> delete(String id) async {
    final used = await ref.read(accountsRepositoryProvider).isUsed(id);
    if (used) return false;
    await ref.read(accountsRepositoryProvider).delete(id);
    await reload();
    return true;
  }
}

final accountsProvider =
    AsyncNotifierProvider<AccountsNotifier, List<Account>>(AccountsNotifier.new);
