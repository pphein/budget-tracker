import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/template.dart';
import 'repo_providers.dart';

class TemplatesNotifier extends AsyncNotifier<List<TxnTemplate>> {
  @override
  Future<List<TxnTemplate>> build() => ref.read(templatesRepositoryProvider).getAll();

  Future<void> reload() async {
    state = AsyncValue.data(await ref.read(templatesRepositoryProvider).getAll());
  }

  Future<void> add(TxnTemplate template) async {
    await ref.read(templatesRepositoryProvider).add(template);
    await reload();
  }

  Future<void> delete(int id) async {
    await ref.read(templatesRepositoryProvider).delete(id);
    await reload();
  }
}

final templatesProvider =
    AsyncNotifierProvider<TemplatesNotifier, List<TxnTemplate>>(TemplatesNotifier.new);
