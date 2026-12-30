import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/debt.dart';
import '../models/tag.dart';
import '../models/transaction.dart';
import '../models/transaction_type.dart';
import 'repo_providers.dart';
import 'tags_provider.dart';
import 'transactions_provider.dart';

const _kDebtPaymentTag = 'Debt Payment';

class DebtsNotifier extends AsyncNotifier<List<Debt>> {
  @override
  Future<List<Debt>> build() => ref.read(debtsRepositoryProvider).getAll();

  Future<void> reload() async {
    state = AsyncValue.data(await ref.read(debtsRepositoryProvider).getAll());
  }

  Future<void> add(Debt debt) async {
    await ref.read(debtsRepositoryProvider).add(debt);
    await reload();
  }

  // Matches web's handleLogDebtPayment (App.js:768-781): logging a payment
  // also posts a real expense transaction tagged "Debt Payment" (auto-creating
  // that tag the first time it's needed), so debt payments show up in expense
  // totals/tag reports like they do on web — not just the debt's own
  // paidAmount counter.
  Future<void> logPayment(int id, double amount) async {
    Debt? debt;
    for (final d in state.valueOrNull ?? const <Debt>[]) {
      if (d.id == id) debt = d;
    }

    await ref.read(debtsRepositoryProvider).logPayment(id, amount);

    final tags = ref.read(tagsProvider).valueOrNull ?? const <Tag>[];
    final hasDebtTag =
        tags.any((t) => t.name == _kDebtPaymentTag && t.type == TransactionType.expense);
    if (!hasDebtTag) {
      await ref.read(tagsProvider.notifier).add(
            Tag(name: _kDebtPaymentTag, type: TransactionType.expense, colorIndex: tags.length % 10),
          );
    }
    await ref.read(transactionsProvider.notifier).add(Txn(
          date: DateTime.now().toIso8601String(),
          type: TransactionType.expense,
          tag: _kDebtPaymentTag,
          amount: amount,
          notes: debt?.name ?? '',
        ));

    await reload();
  }

  Future<void> delete(int id) async {
    await ref.read(debtsRepositoryProvider).delete(id);
    await reload();
  }
}

final debtsProvider = AsyncNotifierProvider<DebtsNotifier, List<Debt>>(DebtsNotifier.new);
