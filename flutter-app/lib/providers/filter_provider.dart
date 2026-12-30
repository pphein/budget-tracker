import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppTab { income, expense, balance }

final selectedTabProvider = StateProvider<AppTab>((ref) => AppTab.income);

/// Defaults to the current year/month, matching the web app. Empty set =
/// "all" for both.
final filterYearsProvider = StateProvider<Set<int>>((ref) => {DateTime.now().year});
final filterMonthsProvider = StateProvider<Set<int>>((ref) => {DateTime.now().month});

final searchQueryProvider = StateProvider<String>((ref) => '');
final tagFilterProvider = StateProvider<Set<String>>((ref) => {});

enum BalanceView { daily, monthly, yearly }

final balanceViewProvider = StateProvider<BalanceView>((ref) => BalanceView.monthly);
