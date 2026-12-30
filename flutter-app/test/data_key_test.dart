import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_app/data/app_database.dart';
import 'package:flutter_app/data/repositories/transactions_repository.dart';
import 'package:flutter_app/models/transaction.dart';
import 'package:flutter_app/models/transaction_type.dart';
import 'package:flutter_app/utils/data_key.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    lockEncryption();
    await AppDatabase.instance.wipeAll();
  });

  group('DEK lifecycle', () {
    test('setup, lock, unlock round-trip', () async {
      expect(await isEncryptionConfigured(), false);
      await setupEncryption('123456');
      expect(await isEncryptionConfigured(), true);
      expect(isUnlocked(), true);

      lockEncryption();
      expect(isUnlocked(), false);

      final ok = await unlockEncryption('123456');
      expect(ok, true);
      expect(isUnlocked(), true);
    });

    test('unlock fails with the wrong PIN', () async {
      await setupEncryption('123456');
      lockEncryption();
      final ok = await unlockEncryption('000000');
      expect(ok, false);
      expect(isUnlocked(), false);
    });

    test('rewrap keeps data readable under the new PIN, not the old one', () async {
      await setupEncryption('111111');
      await rewrapEncryption('222222');
      lockEncryption();

      expect(await unlockEncryption('111111'), false);
      expect(await unlockEncryption('222222'), true);
    });

    test('encryptPayload/decryptPayload round-trips arbitrary JSON-able data', () async {
      await setupEncryption('123456');
      final payload = encryptPayload({'amount': 42.5, 'tag': 'Coffee', 'notes': 'ยาก'});
      final decoded = decryptPayload(payload);
      expect(decoded['amount'], 42.5);
      expect(decoded['tag'], 'Coffee');
      expect(decoded['notes'], 'ยาก');
    });

    test('encryptPayload throws when the DEK is locked', () async {
      expect(() => encryptPayload({'a': 1}), throwsStateError);
    });
  });

  group('TransactionsRepository + encryption', () {
    test('plaintext round-trip when encryption is not configured', () async {
      final db = await AppDatabase.instance.database;
      final repo = TransactionsRepository();
      final saved = await repo.add(Txn(
        date: '2026-01-01T12:00:00',
        type: TransactionType.expense,
        amount: 1000,
        tag: 'Food',
        notes: 'lunch',
      ));
      final raw = await db.query('transactions', where: 'id = ?', whereArgs: [saved.id]);
      expect(raw.single['amount'], 1000.0);
      expect(raw.single['tag'], 'Food');
      expect(raw.single['enc'], null);

      final fetched = await repo.getById(saved.id!);
      expect(fetched!.amount, 1000);
      expect(fetched.tag, 'Food');
    });

    test('sensitive fields move into `enc` once encryption is configured', () async {
      final db = await AppDatabase.instance.database;
      await setupEncryption('123456');
      final repo = TransactionsRepository();
      final saved = await repo.add(Txn(
        date: '2026-01-01T12:00:00',
        type: TransactionType.expense,
        amount: 2500,
        tag: 'Groceries',
        notes: 'weekly shop',
        currency: 'USD',
        origAmount: 1.5,
        fxRate: 1666.0,
      ));

      final raw = await db.query('transactions', where: 'id = ?', whereArgs: [saved.id]);
      // Plaintext columns hold placeholders, not the real values.
      expect(raw.single['amount'], 0.0);
      expect(raw.single['tag'], '');
      expect(raw.single['notes'], '');
      expect(raw.single['currency'], null);
      expect(raw.single['enc'], isNotNull);
      // Plaintext (non-sensitive) columns are untouched.
      expect(raw.single['date'], '2026-01-01T12:00:00');
      expect(raw.single['type'], 'expense');

      // But reading it back through the repository decrypts transparently.
      final fetched = await repo.getById(saved.id!);
      expect(fetched!.amount, 2500);
      expect(fetched.tag, 'Groceries');
      expect(fetched.notes, 'weekly shop');
      expect(fetched.currency, 'USD');
      expect(fetched.origAmount, 1.5);
      expect(fetched.fxRate, 1666.0);
    });

    test('migrating existing plaintext rows encrypts them in place', () async {
      final db = await AppDatabase.instance.database;
      final repo = TransactionsRepository();
      final saved = await repo.add(Txn(
        date: '2026-01-01T12:00:00',
        type: TransactionType.income,
        amount: 500000,
        tag: 'Salary',
      ));

      // Simulates PinSetupScreen's migration step.
      await setupEncryption('123456');
      final existing = await repo.getAll(includeDeleted: true);
      for (final txn in existing) {
        await repo.edit(txn.id!, txn);
      }

      final raw = await db.query('transactions', where: 'id = ?', whereArgs: [saved.id]);
      expect(raw.single['tag'], ''); // encrypted now
      expect(raw.single['enc'], isNotNull);

      final fetched = await repo.getById(saved.id!);
      expect(fetched!.amount, 500000);
      expect(fetched.tag, 'Salary');
    });

    test('disabling encryption decrypts rows back to plaintext and clears `enc`', () async {
      final db = await AppDatabase.instance.database;
      await setupEncryption('123456');
      final repo = TransactionsRepository();
      final saved = await repo.add(Txn(
        date: '2026-01-01T12:00:00',
        type: TransactionType.expense,
        amount: 750,
        tag: 'Transport',
      ));

      // Mirrors confirmAndDisablePin's sequence.
      final existing = await repo.getAll(includeDeleted: true); // decrypted, DEK resident
      await clearWrappedDek();
      for (final txn in existing) {
        await repo.edit(txn.id!, txn);
      }
      lockEncryption();

      expect(await isEncryptionConfigured(), false);
      final raw = await db.query('transactions', where: 'id = ?', whereArgs: [saved.id]);
      expect(raw.single['amount'], 750.0);
      expect(raw.single['tag'], 'Transport');
      expect(raw.single['enc'], null);
    });
  });
}
