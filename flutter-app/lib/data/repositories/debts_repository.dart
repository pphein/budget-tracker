import '../../models/debt.dart';
import '../app_database.dart';

class DebtsRepository {
  Future<List<Debt>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('debts', orderBy: 'id DESC');
    return rows.map(Debt.fromMap).toList();
  }

  Future<Debt> add(Debt debt) async {
    final db = await AppDatabase.instance.database;
    final id = await db.insert('debts', debt.toMap()..remove('id'));
    return debt.copyWith(id: id);
  }

  Future<void> logPayment(int id, double amount) async {
    final db = await AppDatabase.instance.database;
    await db.rawUpdate(
      'UPDATE debts SET paidAmount = paidAmount + ? WHERE id = ?',
      [amount, id],
    );
  }

  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('debts', where: 'id = ?', whereArgs: [id]);
  }
}
