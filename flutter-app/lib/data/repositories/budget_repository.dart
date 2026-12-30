import 'package:sqflite/sqflite.dart';

import '../../models/budget_limit.dart';
import '../app_database.dart';

class BudgetRepository {
  Future<Map<String, double>> getLimits() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('budget_limits');
    return {
      for (final row in rows.map(BudgetLimit.fromMap)) row.tagName: row.limitAmount,
    };
  }

  Future<void> setLimit(String tagName, double? limit) async {
    final db = await AppDatabase.instance.database;
    if (limit == null) {
      await db.delete('budget_limits', where: 'tagName = ?', whereArgs: [tagName]);
    } else {
      await db.insert('budget_limits', {'tagName': tagName, 'limitAmount': limit},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<Map<String, double>> getAllocations(String monthKey) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('envelope_allocations',
        where: 'monthKey = ?', whereArgs: [monthKey]);
    return {
      for (final row in rows) row['tagName'] as String: (row['amount'] as num).toDouble(),
    };
  }

  /// Returns every allocation up to and including [monthKey], keyed by
  /// monthKey then tagName — needed because envelope balances roll forward.
  Future<Map<String, Map<String, double>>> getAllocationsUpTo(String monthKey) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('envelope_allocations',
        where: 'monthKey <= ?', whereArgs: [monthKey], orderBy: 'monthKey ASC');
    final result = <String, Map<String, double>>{};
    for (final row in rows) {
      final mk = row['monthKey'] as String;
      result.putIfAbsent(mk, () => {});
      result[mk]![row['tagName'] as String] = (row['amount'] as num).toDouble();
    }
    return result;
  }

  Future<void> setAllocation(String monthKey, String tagName, double amount) async {
    final db = await AppDatabase.instance.database;
    await db.insert(
      'envelope_allocations',
      {'monthKey': monthKey, 'tagName': tagName, 'amount': amount},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
