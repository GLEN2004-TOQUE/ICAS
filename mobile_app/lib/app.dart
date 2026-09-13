import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'core/constants/app_constants.dart';
import 'core/providers/app_providers.dart';
import 'core/theme/app_theme.dart';
import 'features/alerts/presentation/alerts_screen.dart';
import 'features/chatbot/presentation/chatbot_screen.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/sensor_history/presentation/sensor_history_screen.dart';
import 'features/splash/presentation/splash_screen.dart';
import 'features/tank_monitoring/presentation/tank_monitoring_screen.dart';

/// The root widget.
///
/// Kept small on purpose: it configures the theme and decides between the splash
/// screen and the main shell. All real content lives in the feature folders.
class IcasApp extends StatelessWidget {
  const IcasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppInfo.shortName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: const _AppEntryPoint(),
    );
  }
}

/// Shows the splash screen once, then the main shell.
///
/// A simple boolean is used instead of a routing package because the prototype
/// has no deep links or URL routing to satisfy. When the app grows — or when
/// Firebase Authentication adds a sign-in gate here — this is the single place
/// that needs to become a real router.
class _AppEntryPoint extends StatefulWidget {
  const _AppEntryPoint();

  @override
  State<_AppEntryPoint> createState() => _AppEntryPointState();
}

class _AppEntryPointState extends State<_AppEntryPoint> {
  bool _splashFinished = false;

  @override
  Widget build(BuildContext context) {
    if (!_splashFinished) {
      return SplashScreen(
        onFinished: () => setState(() => _splashFinished = true),
      );
    }
    return const MainShell();
  }
}

/// The five main destinations, behind a bottom navigation bar.
///
/// [IndexedStack] keeps every tab alive, so scroll positions and the chat
/// conversation survive switching tabs. That costs a little memory but is the
/// behaviour users expect from a monitoring app.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _selectedIndex = 0;

  /// Dashboard is index 0, so it is the screen the app opens on.
  static const List<Widget> _screens = [
    DashboardScreen(),
    TankMonitoringScreen(),
    SensorHistoryScreen(),
    AlertsScreen(),
    ChatbotScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final unreadAlerts = ref.watch(unreadAlertCountProvider).value ?? 0;

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          const NavigationDestination(
            icon: Icon(Icons.monitor_heart_outlined),
            selectedIcon: Icon(Icons.monitor_heart),
            label: 'Monitoring',
          ),
          const NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            // The badge is hidden at zero so the bar stays calm when there is
            // nothing to act on.
            icon: Badge.count(
              count: unreadAlerts,
              isLabelVisible: unreadAlerts > 0,
              child: const Icon(Icons.notifications_outlined),
            ),
            selectedIcon: Badge.count(
              count: unreadAlerts,
              isLabelVisible: unreadAlerts > 0,
              child: const Icon(Icons.notifications),
            ),
            label: 'Alerts',
          ),
          const NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Assistant',
          ),
        ],
      ),
    );
  }
}
