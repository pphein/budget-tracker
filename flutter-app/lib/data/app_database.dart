import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'default_tags.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'budget_tracker.db');
    return openDatabase(
      path,
      version: 2,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // At-rest encryption support (see lib/utils/data_key.dart): when a
          // PIN is set up, sensitive fields move into this encrypted blob;
          // amount/origAmount/notes/tag/attachmentPath/currency/fxRate then
          // hold placeholder values instead (see transactions_repository.dart
          // — amount/tag are NOT NULL and can't just go to NULL).
          await db.execute('ALTER TABLE transactions ADD COLUMN enc TEXT');
        }
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE tags (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            type TEXT NOT NULL,
            colorIndex INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE accounts (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            colorIndex INTEGER NOT NULL,
            archived INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date TEXT NOT NULL,
            type TEXT NOT NULL,
            accountId TEXT NOT NULL DEFAULT 'cash',
            toAccountId TEXT,
            deletedAt TEXT,
            cleared INTEGER NOT NULL DEFAULT 0,
            amount REAL NOT NULL,
            origAmount REAL,
            notes TEXT NOT NULL DEFAULT '',
            tag TEXT NOT NULL,
            attachmentPath TEXT,
            currency TEXT,
            fxRate REAL,
            enc TEXT
          )
        ''');
        await db.execute('CREATE INDEX idx_tx_date ON transactions(date)');
        await db.execute('CREATE INDEX idx_tx_account ON transactions(accountId)');
        await db.execute('''
          CREATE TABLE debts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            principal REAL NOT NULL,
            paidAmount REAL NOT NULL DEFAULT 0,
            interestRate REAL,
            dueDate TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE savings_goals (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            targetAmount REAL NOT NULL,
            startDate TEXT,
            deadline TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE recurring_rules (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            active INTEGER NOT NULL DEFAULT 1,
            type TEXT NOT NULL,
            tag TEXT NOT NULL,
            amount REAL NOT NULL,
            notes TEXT NOT NULL DEFAULT '',
            accountId TEXT,
            toAccountId TEXT,
            frequency TEXT NOT NULL,
            nextDate TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE templates (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT NOT NULL,
            label TEXT NOT NULL,
            tag TEXT NOT NULL,
            amount REAL NOT NULL,
            notes TEXT NOT NULL DEFAULT '',
            accountId TEXT,
            toAccountId TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE reminders (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            dueDate TEXT NOT NULL,
            amount REAL,
            notes TEXT,
            dismissed INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE assets (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            type TEXT NOT NULL,
            value REAL,
            goldUnits REAL
          )
        ''');
        await db.execute('''
          CREATE TABLE budget_limits (
            tagName TEXT PRIMARY KEY,
            limitAmount REAL NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE envelope_allocations (
            monthKey TEXT NOT NULL,
            tagName TEXT NOT NULL,
            amount REAL NOT NULL,
            PRIMARY KEY (monthKey, tagName)
          )
        ''');

        await db.insert('accounts', {
          'id': 'cash',
          'name': 'Cash',
          'colorIndex': 0,
          'archived': 0,
        });
        final batch = db.batch();
        for (final tag in defaultTags) {
          batch.insert('tags', tag.toMap()..remove('id'));
        }
        await batch.commit(noResult: true);
      },
    );
  }

  Future<void> wipeAll() async {
    final db = await database;
    final batch = db.batch();
    for (final table in [
      'transactions',
      'tags',
      'accounts',
      'debts',
      'savings_goals',
      'recurring_rules',
      'templates',
      'reminders',
      'assets',
      'budget_limits',
      'envelope_allocations',
    ]) {
      batch.delete(table);
    }
    await batch.commit(noResult: true);
    batch.insert('accounts', {
      'id': 'cash',
      'name': 'Cash',
      'colorIndex': 0,
      'archived': 0,
    });
    for (final tag in defaultTags) {
      batch.insert('tags', tag.toMap()..remove('id'));
    }
    await batch.commit(noResult: true);
  }
}
