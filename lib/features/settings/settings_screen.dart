import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/v1_defaults.dart';
import '../../core/permissions/app_permissions.dart';
import '../../core/services/csv_export_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/utils/date_utils.dart';
import '../money/money_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _allData = true;
  bool _exporting = false;
  CsvExportResult? _lastExport;

  String? get _activeMonthKey =>
      _allData ? null : MoneyController.instance.selectedMonthKey;

  Future<void> _saveCsvFiles() async {
    setState(() => _exporting = true);
    try {
      final result = await CsvExportService.instance.saveAllCsvFiles(
        monthKey: _activeMonthKey,
      );
      if (!mounted) return;
      setState(() => _lastExport = result);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.usedPublicDownloads
                ? 'Saved 3 CSV files to Downloads/Manikutti!'
                : 'Saved 3 CSV files to app folder.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _copyCsv({required bool diary}) async {
    try {
      final csv = diary
          ? await CsvExportService.instance.loadDailyLogsCsv(
              monthKey: _activeMonthKey,
            )
          : await CsvExportService.instance.loadTransactionsCsv(
              monthKey: _activeMonthKey,
            );
      await Clipboard.setData(ClipboardData(text: csv));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            diary
                ? 'Diary CSV copied — paste into Google Sheets!'
                : 'Transactions CSV copied — paste into Google Sheets!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Copy failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final permissionService = PermissionService.instance;
    final themeController = ThemeController.instance;
    final role = permissionService.currentRole;
    final canExport = permissionService.can(AppPermission.exportData);
    final selectedMonthLabel = AppDateUtils.formatMonth(
      MoneyController.instance.selectedMonth,
    );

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
          if (canExport) ...[
            const SizedBox(height: 16),
            Text(
              'Backup & Google Sheets CSV',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'All entries stay saved locally on your phone (SQLite). '
                      'Connecting Google Sheets later uploads your data without deleting it.',
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        segments: [
                          const ButtonSegment(
                            value: true,
                            label: Text('All Data'),
                          ),
                          ButtonSegment(
                            value: false,
                            label: Text(selectedMonthLabel),
                          ),
                        ],
                        selected: {_allData},
                        onSelectionChanged: (values) {
                          setState(() => _allData = values.first);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.brandTeal,
                        ),
                        onPressed: _exporting ? null : _saveCsvFiles,
                        icon: _exporting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.download_outlined),
                        label: const Text('Save CSV Files (All 3 Tabs)'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _copyCsv(diary: false),
                            icon: const Icon(Icons.copy_outlined, size: 16),
                            label: const Text('Copy Money'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _copyCsv(diary: true),
                            icon: const Icon(Icons.copy_outlined, size: 16),
                            label: const Text('Copy Diary'),
                          ),
                        ),
                      ],
                    ),
                    if (_lastExport != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.incomeGreen.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Exported ${_lastExport!.transactionCount} transactions, '
                          '${_lastExport!.dailyLogCount} diary logs, '
                          '${_lastExport!.fixedBillCount} fixed bills.\n'
                          'Folder: ${_lastExport!.directoryPath}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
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
