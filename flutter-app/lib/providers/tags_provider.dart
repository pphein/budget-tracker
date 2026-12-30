import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/tag.dart';
import 'repo_providers.dart';

class TagsNotifier extends AsyncNotifier<List<Tag>> {
  @override
  Future<List<Tag>> build() => ref.read(tagsRepositoryProvider).getAll();

  Future<void> reload() async {
    state = AsyncValue.data(await ref.read(tagsRepositoryProvider).getAll());
  }

  Future<void> add(Tag tag) async {
    await ref.read(tagsRepositoryProvider).add(tag);
    await reload();
  }

  Future<void> edit(int id, {String? name, int? colorIndex}) async {
    await ref.read(tagsRepositoryProvider).edit(id, name: name, colorIndex: colorIndex);
    await reload();
  }

  Future<void> delete(int id) async {
    await ref.read(tagsRepositoryProvider).delete(id);
    await reload();
  }

  Future<void> syncDefaults() async {
    await ref.read(tagsRepositoryProvider).syncDefaults();
    await reload();
  }
}

final tagsProvider = AsyncNotifierProvider<TagsNotifier, List<Tag>>(TagsNotifier.new);
