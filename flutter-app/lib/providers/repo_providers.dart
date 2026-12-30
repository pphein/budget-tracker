import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/accounts_repository.dart';
import '../data/repositories/assets_repository.dart';
import '../data/repositories/budget_repository.dart';
import '../data/repositories/debts_repository.dart';
import '../data/repositories/recurring_repository.dart';
import '../data/repositories/reminders_repository.dart';
import '../data/repositories/savings_goals_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/tags_repository.dart';
import '../data/repositories/templates_repository.dart';
import '../data/repositories/transactions_repository.dart';

final tagsRepositoryProvider = Provider((ref) => TagsRepository());
final transactionsRepositoryProvider = Provider((ref) => TransactionsRepository());
final accountsRepositoryProvider = Provider((ref) => AccountsRepository());
final debtsRepositoryProvider = Provider((ref) => DebtsRepository());
final savingsGoalsRepositoryProvider = Provider((ref) => SavingsGoalsRepository());
final recurringRepositoryProvider = Provider(
    (ref) => RecurringRepository(ref.read(transactionsRepositoryProvider)));
final templatesRepositoryProvider = Provider((ref) => TemplatesRepository());
final remindersRepositoryProvider = Provider((ref) => RemindersRepository());
final assetsRepositoryProvider = Provider((ref) => AssetsRepository());
final budgetRepositoryProvider = Provider((ref) => BudgetRepository());
final settingsRepositoryProvider = Provider((ref) => SettingsRepository());
