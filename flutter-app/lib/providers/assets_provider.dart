import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/asset.dart';
import 'repo_providers.dart';

class AssetsNotifier extends AsyncNotifier<List<Asset>> {
  @override
  Future<List<Asset>> build() => ref.read(assetsRepositoryProvider).getAll();

  Future<void> reload() async {
    state = AsyncValue.data(await ref.read(assetsRepositoryProvider).getAll());
  }

  Future<void> add(Asset asset) async {
    await ref.read(assetsRepositoryProvider).add(asset);
    await reload();
  }

  Future<void> delete(int id) async {
    await ref.read(assetsRepositoryProvider).delete(id);
    await reload();
  }
}

final assetsProvider = AsyncNotifierProvider<AssetsNotifier, List<Asset>>(AssetsNotifier.new);
