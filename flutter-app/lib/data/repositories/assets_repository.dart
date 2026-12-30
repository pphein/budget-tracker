import '../../models/asset.dart';
import '../app_database.dart';

class AssetsRepository {
  Future<List<Asset>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('assets', orderBy: 'id DESC');
    return rows.map(Asset.fromMap).toList();
  }

  Future<Asset> add(Asset asset) async {
    final db = await AppDatabase.instance.database;
    final id = await db.insert('assets', asset.toMap()..remove('id'));
    return Asset(
      id: id,
      name: asset.name,
      type: asset.type,
      value: asset.value,
      goldUnits: asset.goldUnits,
    );
  }

  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('assets', where: 'id = ?', whereArgs: [id]);
  }
}
