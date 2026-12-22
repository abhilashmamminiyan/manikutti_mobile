import 'package:flutter/material.dart';

import '../../core/constants/v1_defaults.dart';
import '../../core/permissions/app_permissions.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/utils/date_utils.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final permissionService = PermissionService.instance;
    final themeController = ThemeController.instance;
    final role = permissionService.currentRole;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings & Permissions',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.person_outline,
                color: AppTheme.brandTeal,
              ),
              title: Text(
                role.label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(role.description),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Appearance',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: themeController,
            builder: (context, _) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.dark_mode_outlined,
                            color: AppTheme.brandTeal,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Theme Mode',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text('System'),
                              icon: Icon(Icons.settings_brightness_outlined),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text('Light'),
                              icon: Icon(Icons.light_mode_outlined),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text('Dark'),
                              icon: Icon(Icons.dark_mode_outlined),
                            ),
                          ],
                          selected: {themeController.themeMode},
                          onSelectionChanged: (values) {
                            themeController.setThemeMode(values.first);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            'Active Role Permissions',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: AppPermission.values.map((permission) {
                final allowed = permissionService.can(permission);
                return ListTile(
                  dense: true,
                  leading: Icon(
                    allowed ? Icons.check_circle : Icons.lock_outline,
                    color: allowed ? AppTheme.incomeGreen : Colors.grey,
                    size: 20,
                  ),
                  title: Text(permission.label),
                  trailing: Text(
                    allowed ? 'Enabled' : 'Off (v1)',
                    style: TextStyle(
                      color: allowed ? AppTheme.incomeGreen : Colors.grey,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '2027 Budget Defaults',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  dense: true,
                  title: const Text('Basic Monthly Salary'),
                  trailing: Text(
                    AppDateUtils.formatRupees(V1Defaults.basicSalary),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                ListTile(
                  dense: true,
                  title: const Text('Total Fixed Expenses'),
                  trailing: Text(
                    AppDateUtils.formatRupees(V1Defaults.totalFixedMonthly),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                ListTile(
                  dense: true,
                  title: const Text('Base Buffer (Before Bonuses)'),
                  trailing: Text(
                    AppDateUtils.formatRupees(V1Defaults.monthlyBaseBuffer),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.brandTeal,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
