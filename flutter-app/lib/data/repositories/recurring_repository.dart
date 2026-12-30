import 'package:intl/intl.dart';

import '../../models/recurring_rule.dart';
import '../../models/transaction.dart';
import '../app_database.dart';
import 'transactions_repository.dart';

final _dateFmt = DateFormat('yyyy-MM-dd');

class RecurringRepository {
  final TransactionsRepository _transactions;
  RecurringRepository(this._transactions);

  Future<List<RecurringRule>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('recurring_rules', orderBy: 'nextDate ASC');
    return rows.map(RecurringRule.fromMap).toList();
  }

  Future<RecurringRule> add(RecurringRule rule) async {
    final db = await AppDatabase.instance.database;
    final id = await db.insert('recurring_rules', rule.toMap()..remove('id'));
    return rule.copyWith(id: id);
  }

  Future<void> edit(RecurringRule rule) async {
    final db = await AppDatabase.instance.database;
    await db.update('recurring_rules', rule.toMap()..remove('id'),
        where: 'id = ?', whereArgs: [rule.id]);
  }

  Future<void> setActive(int id, bool active) async {
    final db = await AppDatabase.instance.database;
    await db.update('recurring_rules', {'active': active ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('recurring_rules', where: 'id = ?', whereArgs: [id]);
  }

  /// Materializes any rule whose `nextDate` is due (<= today), looping to
  /// catch up on multiple missed periods, advancing `nextDate` each time.
  /// Returns the number of transactions created.
  Future<int> processDue() async {
    final rules = await getAll();
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    var created = 0;

    for (final rule in rules.where((r) => r.active)) {
      var next = DateTime.parse(rule.nextDate);
      var current = rule;
      var guard = 0;
      while (!next.isAfter(todayOnly) && guard < 500) {
        guard++;
        await _transactions.add(Txn(
          // Noon, not midnight — matches web's `nextDate + 'T12:00:00'`
          // (src/utils/recurring.js:47), which avoids the created
          // transaction's date shifting to the previous/next calendar day
          // near a timezone boundary.
          date: '${current.nextDate}T12:00:00',
          type: current.type,
          accountId: current.accountId ?? 'cash',
          toAccountId: current.toAccountId,
          amount: current.amount,
          notes: current.notes,
          tag: current.tag,
        ));
        created++;
        next = advanceByFrequency(next, current.frequency);
        current = current.copyWith(nextDate: _dateFmt.format(next));
      }
      if (current.nextDate != rule.nextDate) {
        await edit(current);
      }
    }
    return created;
  }
}
