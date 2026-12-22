import 'package:flutter/material.dart';

import '../../core/permissions/app_permissions.dart';
import '../daily_log/daily_log_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../fixed_bills/fixed_bills_screen.dart';
import '../money/money_screen.dart';
import '../settings/settings_screen.dart';

/// Main 4-tab navigation shell for Manikutti v1.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  static const List<String> _titles = [
    'Manikutti',
    'Money',
    'Fixed Bills',
    '2027 Diary',
  ];

  late final List<Widget> _pages = [
    DashboardScreen(
      onNavigateTab: (index) => setState(() => _selectedIndex = index),
    ),
    const MoneyScreen(),
    const FixedBillsScreen(),
    const DailyLogScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final canViewSettings = PermissionService.instance.can(
      AppPermission.manageSettings,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _titles[_selectedIndex],
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (canViewSettings)
            IconButton(
              tooltip: 'Settings & Permissions',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen(),
                  ),
                );
              },
            ),
        ],
      ),
      body: IndexedStack(index: _selectedIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.swap_vert_circle_outlined),
            selectedIcon: Icon(Icons.swap_vert_circle),
            label: 'Money',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Fixed',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note),
            label: 'Diary',
          ),
        ],
      ),
    );
  }
}
