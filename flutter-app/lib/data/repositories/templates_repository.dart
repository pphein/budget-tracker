import '../../models/template.dart';
import '../app_database.dart';

class TemplatesRepository {
  Future<List<TxnTemplate>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('templates', orderBy: 'id DESC');
    return rows.map(TxnTemplate.fromMap).toList();
  }

  Future<TxnTemplate> add(TxnTemplate template) async {
    final db = await AppDatabase.instance.database;
    final id = await db.insert('templates', template.toMap()..remove('id'));
    return TxnTemplate(
      id: id,
      type: template.type,
      label: template.label,
      tag: template.tag,
      amount: template.amount,
      notes: template.notes,
      accountId: template.accountId,
      toAccountId: template.toAccountId,
    );
  }

  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('templates', where: 'id = ?', whereArgs: [id]);
  }
}
