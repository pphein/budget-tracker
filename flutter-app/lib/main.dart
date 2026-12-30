import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/recurring_provider.dart';
import 'providers/security_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/home/home_shell.dart';
import 'screens/security/pin_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const ProviderScope(child: BudgetTrackerApp()));
}

class BudgetTrackerApp extends ConsumerWidget {
  const BudgetTrackerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorTheme = ref.watch(colorThemeProvider).valueOrNull ?? 'blue';
    final darkModeOverride = ref.watch(darkModeProvider).valueOrNull;

    return MaterialApp(
      title: 'Budget Tracker',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(colorTheme, Brightness.light),
      darkTheme: buildAppTheme(colorTheme, Brightness.dark),
      themeMode: darkModeOverride == null
          ? ThemeMode.system
          : (darkModeOverride ? ThemeMode.dark : ThemeMode.light),
      home: const AppRoot(),
    );
  }
}

/// Decides between the PIN lock screen and the main app shell, and kicks off
/// one-time startup work (processing due recurring transactions) once
/// unlocked — mirrors App.js's root-level gating.
class AppRoot extends ConsumerStatefulWidget {
  const AppRoot({super.key});

  @override
  ConsumerState<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends ConsumerState<AppRoot> with WidgetsBindingObserver {
  bool _processedRecurringThisSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final security = ref.read(securitySettingsProvider).valueOrNull;
    if (security == null) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      ref.read(appLockProvider.notifier).recordActivity();
    } else if (state == AppLifecycleState.resumed) {
      ref.read(appLockProvider.notifier).lockIfTimedOut(
            pinEnabled: security.pinEnabled,
            lockTimeoutMinutes: security.lockTimeoutMinutes,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final securityAsync = ref.watch(securitySettingsProvider);
    final isLocked = ref.watch(appLockProvider);

    return securityAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, st) => Scaffold(body: Center(child: Text('Error: $e'))),
      data: (security) {
        final locked = security.pinEnabled && isLocked;
        if (locked) return const PinScreen();

        if (!_processedRecurringThisSession) {
          _processedRecurringThisSession = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref.read(recurringProvider.notifier).processDue();
          });
        }
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => ref.read(appLockProvider.notifier).recordActivity(),
          child: const HomeShell(),
        );
      },
    );
  }
}
