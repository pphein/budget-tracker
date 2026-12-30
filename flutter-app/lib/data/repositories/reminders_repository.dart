import '../../models/reminder.dart';
import '../app_database.dart';

class RemindersRepository {
  Future<List<Reminder>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('reminders', orderBy: 'dueDate ASC');
    return rows.map(Reminder.fromMap).toList();
  }

  Future<Reminder> add(Reminder reminder) async {
    final db = await AppDatabase.instance.database;
    final id = await db.insert('reminders', reminder.toMap()..remove('id'));
    return Reminder(
      id: id,
      name: reminder.name,
      dueDate: reminder.dueDate,
      amount: reminder.amount,
      notes: reminder.notes,
      dismissed: reminder.dismissed,
    );
  }

  Future<void> setDismissed(int id, bool dismissed) async {
    final db = await AppDatabase.instance.database;
    await db.update('reminders', {'dismissed': dismissed ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('reminders', where: 'id = ?', whereArgs: [id]);
  }
}
