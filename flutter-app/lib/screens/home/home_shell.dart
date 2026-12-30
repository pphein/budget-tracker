import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/t.dart';
import '../../providers/filter_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../widgets/reports/report_i18n.dart';
import '../reminders/reminders_screen.dart';
import '../settings/settings_screen.dart';
import 'balance_tab.dart';
import 'expense_tab.dart';
import 'income_tab.dart';

/// Session-only — dismissing the overdue banner just hides it until the
/// app restarts, matching the web app (it doesn't mark reminders as
/// dismissed, that's a separate persistent action within RemindersScreen).
final _overdueBannerDismissedProvider = StateProvider<bool>((ref) => false);

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(selectedTabProvider);
    final overdue = ref.watch(overdueRemindersProvider);
    final bannerDismissed = ref.watch(_overdueBannerDismissedProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budget Tracker'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          IndexedStack(
            index: tab.index,
            children: const [IncomeTab(), ExpenseTab(), BalanceTab()],
          ),
          if (overdue.isNotEmpty && !bannerDismissed)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Material(
                color: Colors.red,
                borderRadius: BorderRadius.circular(12),
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${overdue.length} ${overdue.length > 1 ? rt(ref, 'overdueBills') : rt(ref, 'overdueBill')}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          foregroundColor: Colors.white,
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        ),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const RemindersScreen()),
                        ),
                        child: Text(rt(ref, 'view'), style: const TextStyle(fontSize: 12)),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close, color: Colors.white70, size: 18),
                        onPressed: () =>
                            ref.read(_overdueBannerDismissedProvider.notifier).state = true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab.index,
        onDestinationSelected: (i) =>
            ref.read(selectedTabProvider.notifier).state = AppTab.values[i],
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.arrow_upward_outlined),
            selectedIcon: const Icon(Icons.arrow_upward, color: Colors.green),
            label: t(ref, 'tab.income'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.arrow_downward_outlined),
            selectedIcon: const Icon(Icons.arrow_downward, color: Colors.red),
            label: t(ref, 'tab.expense'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart, color: Theme.of(context).colorScheme.primary),
            label: t(ref, 'tab.balance'),
          ),
        ],
      ),
    );
  }
}
