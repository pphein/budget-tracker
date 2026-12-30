import 'dart:convert';

import '../../models/transaction.dart';
import '../../utils/data_key.dart';
import '../app_database.dart';

// Matches web's PLAINTEXT_FIELDS/SENSITIVE_FIELDS split (src/db.js) — these
// column names stay real/queryable so the DB can still filter/sort on them
// (date, deletedAt, cleared, etc.); everything else about a transaction goes
// into the encrypted `enc` blob when a PIN is configured. `id` isn't listed
// since it's never part of a writable map.
const _sensitiveKeys = ['amount', 'origAmount', 'notes', 'tag', 'attachmentPath', 'currency', 'fxRate'];

/// Encrypts the sensitive fields of a transaction map into the `enc` column
/// when encryption is configured; otherwise just ensures `enc` is explicitly
/// cleared (a bare `db.update` that omits a column leaves its old value
/// untouched — explicit is required here, not optional, or disabling
/// encryption would leave a stale ciphertext blob next to the restored
/// plaintext).
Future<Map<String, Object?>> _encodeForStorage(Map<String, Object?> map) async {
  if (!await isEncryptionConfigured()) {
    return {...map, 'enc': null};
  }
  final sensitive = <String, Object?>{};
  final plain = Map<String, Object?>.from(map);
  for (final key in _sensitiveKeys) {
    sensitive[key] = plain[key];
  }
  // amount/tag are NOT NULL columns — can't blank them to null, so store an
  // inert placeholder; the real values live only in `enc` from here on.
  plain['amount'] = 0.0;
  plain['tag'] = '';
  plain['origAmount'] = null;
  plain['notes'] = '';
  plain['attachmentPath'] = null;
  plain['currency'] = null;
  plain['fxRate'] = null;
  plain['enc'] = jsonEncode(encryptPayload(sensitive).toMap());
  return plain;
}

Map<String, Object?> _decodeFromStorage(Map<String, Object?> row) {
  final encStr = row['enc'] as String?;
  if (encStr == null) return row;
  final payload = EncryptedPayload.fromMap(jsonDecode(encStr) as Map<String, Object?>);
  return {...row, ...decryptPayload(payload)};
}

class TransactionsRepository {
  Future<List<Txn>> getAll({bool includeDeleted = false}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'transactions',
      where: includeDeleted ? null : 'deletedAt IS NULL',
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(_decodeFromStorage).map(Txn.fromMap).toList();
  }

  Future<List<Txn>> getTrashed() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'transactions',
      where: 'deletedAt IS NOT NULL',
      orderBy: 'deletedAt DESC',
    );
    return rows.map(_decodeFromStorage).map(Txn.fromMap).toList();
  }

  Future<Txn?> getById(int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('transactions', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Txn.fromMap(_decodeFromStorage(rows.first));
  }

  Future<Txn> add(Txn txn) async {
    final db = await AppDatabase.instance.database;
    final map = await _encodeForStorage(txn.toMap()..remove('id'));
    final id = await db.insert('transactions', map);
    return txn.copyWith(id: id);
  }

  Future<Txn?> edit(int id, Txn updated) async {
    final db = await AppDatabase.instance.database;
    final map = await _encodeForStorage(updated.toMap()..remove('id'));
    final count = await db.update(
      'transactions',
      map,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (count == 0) return null;
    return updated.copyWith(id: id);
  }

  /// Soft-delete (moves to Trash).
  Future<void> softDelete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'transactions',
      {'deletedAt': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> restore(int id) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'transactions',
      {'deletedAt': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Permanently removes a row (from Trash).
  Future<void> permanentlyDelete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> purgeOlderThan(Duration age) async {
    final db = await AppDatabase.instance.database;
    final cutoff = DateTime.now().subtract(age).toIso8601String();
    await db.delete(
      'transactions',
      where: 'deletedAt IS NOT NULL AND deletedAt < ?',
      whereArgs: [cutoff],
    );
  }

  Future<void> setCleared(int id, bool cleared) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'transactions',
      {'cleared': cleared ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> clearAll() async {
    final db = await AppDatabase.instance.database;
    await db.delete('transactions');
  }
}
