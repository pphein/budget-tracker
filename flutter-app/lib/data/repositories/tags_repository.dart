import '../../models/tag.dart';
import '../app_database.dart';
import '../default_tags.dart';

class TagsRepository {
  Future<List<Tag>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('tags', orderBy: 'id ASC');
    return rows.map(Tag.fromMap).toList();
  }

  Future<Tag> add(Tag tag) async {
    final db = await AppDatabase.instance.database;
    final id = await db.insert('tags', tag.toMap()..remove('id'));
    return tag.copyWith(id: id);
  }

  Future<void> edit(int id, {String? name, int? colorIndex}) async {
    final db = await AppDatabase.instance.database;
    final updates = <String, Object?>{};
    if (name != null) updates['name'] = name;
    if (colorIndex != null) updates['colorIndex'] = colorIndex;
    if (updates.isEmpty) return;
    await db.update('tags', updates, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('tags', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clear() async {
    final db = await AppDatabase.instance.database;
    await db.delete('tags');
  }

  /// Adds any default tag whose name (case-insensitive) isn't already present.
  Future<List<Tag>> syncDefaults() async {
    final db = await AppDatabase.instance.database;
    final existing = await getAll();
    final names = existing.map((t) => t.name.toLowerCase()).toSet();
    final missing = defaultTags.where((t) => !names.contains(t.name.toLowerCase()));
    final batch = db.batch();
    for (final tag in missing) {
      batch.insert('tags', tag.toMap()..remove('id'));
    }
    await batch.commit(noResult: true);
    return getAll();
  }
}
