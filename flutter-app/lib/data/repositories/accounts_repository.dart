import '../../models/account.dart';
import '../app_database.dart';

class AccountsRepository {
  Future<List<Account>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('accounts', orderBy: 'archived ASC, name ASC');
    return rows.map(Account.fromMap).toList();
  }

  Future<Account> add(Account account) async {
    final db = await AppDatabase.instance.database;
    await db.insert('accounts', account.toMap());
    return account;
  }

  Future<void> setArchived(String id, bool archived) async {
    final db = await AppDatabase.instance.database;
    await db.update('accounts', {'archived': archived ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> delete(String id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('accounts', where: 'id = ?', whereArgs: [id]);
  }

  Future<bool> isUsed(String id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'transactions',
      where: 'accountId = ? OR toAccountId = ?',
      whereArgs: [id, id],
      limit: 1,
    );
    return rows.isNotEmpty;
  }
}
