import '../../models/savings_goal.dart';
import '../app_database.dart';

class SavingsGoalsRepository {
  Future<List<SavingsGoal>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('savings_goals', orderBy: 'id DESC');
    return rows.map(SavingsGoal.fromMap).toList();
  }

  Future<SavingsGoal> add(SavingsGoal goal) async {
    final db = await AppDatabase.instance.database;
    final id = await db.insert('savings_goals', goal.toMap()..remove('id'));
    return goal.copyWith(id: id);
  }

  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('savings_goals', where: 'id = ?', whereArgs: [id]);
  }
}
