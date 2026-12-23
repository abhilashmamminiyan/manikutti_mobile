import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/v1_defaults.dart';
import '../../core/permissions/app_permissions.dart';
import '../../core/services/app_lock_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/csv_export_service.dart';
import '../../core/services/custom_options_service.dart';
import '../../core/services/salary_settings_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/utils/date_utils.dart';
import '../auth/pin_lock_screen.dart';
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

  // Email OTP state for Google Sheet sync (Option A — existing Manikutti API)
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  String? _otpVerificationToken;
  bool _authBusy = false;

  String? get _activeMonthKey =>
      _allData ? null : MoneyController.instance.selectedMonthKey;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    setState(() => _authBusy = true);
    try {
      final token = await AuthService.instance.sendOtp(_emailController.text);
      if (!mounted) return;
      setState(() => _otpVerificationToken = token);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('6-digit OTP sent to your email!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _authBusy = false);
    }
  }

  Future<void> _verifyAndSync() async {
    final otpToken = _otpVerificationToken;
    if (otpToken == null) return;
    setState(() => _authBusy = true);
    try {
      await AuthService.instance.verifyOtp(
        rawEmail: _emailController.text,
        otp: _otpController.text,
        verificationToken: otpToken,
      );
      if (!mounted) return;
      setState(() {
        _otpVerificationToken = null;
        _otpController.clear();
      });
      await _syncNow();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _authBusy = false);
    }
  }

  Future<void> _syncNow() async {
    try {
      final result = await SyncService.instance.syncNow();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Synced! +${result.uploadedTransactions} money, '
            '+${result.uploadedDailyLogs} diary, '
            '-${result.deletedRemoteCount} deleted '
            '(total ${result.totalTransactions} / ${result.totalDailyLogs}).',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _editBasicSalary() async {
    final current = SalarySettingsService.instance.basicSalary;
    final controller = TextEditingController(
      text: current == current.roundToDouble()
          ? current.toStringAsFixed(0)
          : current.toStringAsFixed(2),
    );

    final updated = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Basic Monthly Salary'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Monthly Basic Salary (₹)',
            prefixText: '₹ ',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.brandTeal),
            onPressed: () {
              final parsed = double.tryParse(controller.text.trim());
              if (parsed == null || parsed <= 0) return;
              Navigator.of(dialogContext).pop(parsed);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    controller.dispose();
    if (updated != null) {
      await SalarySettingsService.instance.setBasicSalary(updated);
    }
  }

  Future<void> _setupPin() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const PinLockScreen(isSetup: true)),
    );
  }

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
    final authService = AuthService.instance;
    final syncService = SyncService.instance;
    final lockService = AppLockService.instance;
    final salaryService = SalarySettingsService.instance;
    final optionsService = CustomOptionsService.instance;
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
            'Security',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: lockService,
            builder: (context, _) {
              final enabled = lockService.isEnabled && lockService.hasPin;
              return Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.lock_outline,
                        color: AppTheme.brandTeal,
                      ),
                      title: const Text(
                        '4-Digit PIN Lock',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        enabled
                            ? 'Required every time you open Manikutti'
                            : 'Off — tap to set a quick 4-digit PIN',
                      ),
                      value: enabled,
                      onChanged: (turnOn) async {
                        if (turnOn) {
                          await _setupPin();
                        } else {
                          await lockService.disableLock();
                        }
                      },
                    ),
                    if (enabled)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.pin_outlined, size: 20),
                        title: const Text('Change 4-Digit PIN'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _setupPin,
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            'Cloud Sync (Google Sheet)',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: Listenable.merge([authService, syncService]),
            builder: (context, _) {
              final signedIn = authService.isSignedIn;
              final lastSync = syncService.lastSyncAt;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!signedIn) ...[
                        const Text(
                          'Sign in with Email OTP to auto-sync your 2027 tabs '
                          '(Transactions_2027, Fixed_Bills_2027, Daily_Logs_2027) '
                          'using the existing Manikutti Google Sheet setup. '
                          'Your local December data is never deleted.',
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: 'Email Address',
                            prefixIcon: const Icon(Icons.email_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        if (_otpVerificationToken != null) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _otpController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: '6-digit OTP',
                              prefixIcon: const Icon(Icons.pin_outlined),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.brandTeal,
                            ),
                            onPressed: _authBusy
                                ? null
                                : (_otpVerificationToken == null
                                      ? _sendOtp
                                      : _verifyAndSync),
                            icon: _authBusy
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    _otpVerificationToken == null
                                        ? Icons.send_outlined
                                        : Icons.verified_outlined,
                                  ),
                            label: Text(
                              _otpVerificationToken == null
                                  ? 'Send OTP'
                                  : 'Verify & Sync Now',
                            ),
                          ),
                        ),
                      ] else ...[
                        Row(
                          children: [
                            const Icon(
                              Icons.cloud_done_outlined,
                              color: AppTheme.incomeGreen,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    authService.userEmail ?? '',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    lastSync == null
                                        ? 'Not synced yet • ${syncService.pendingCount} pending'
                                        : 'Last sync: ${AppDateUtils.formatDay(lastSync)} • ${syncService.pendingCount} pending',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (syncService.lastError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            syncService.lastError!,
                            style: const TextStyle(
                              color: AppTheme.expenseRed,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.brandTeal,
                                ),
                                onPressed: syncService.isSyncing
                                    ? null
                                    : _syncNow,
                                icon: syncService.isSyncing
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.sync),
                                label: const Text('Sync Now'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: syncService.isSyncing
                                  ? null
                                  : () async {
                                      await authService.signOut();
                                    },
                              child: const Text('Sign Out'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Signing out never deletes local data on your phone.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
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
                      'Exporting CSV is optional for manual Google Sheets backup.',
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
            '2027 Budget Defaults',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: Listenable.merge([salaryService, optionsService]),
            builder: (context, _) {
              final salary = salaryService.basicSalary;
              final baseBuffer = salary - V1Defaults.totalFixedMonthly;
              final hiddenCount = optionsService.totalHiddenCount;

              return Card(
                child: Column(
                  children: [
                    ListTile(
                      dense: true,
                      title: const Text('Basic Monthly Salary'),
                      subtitle: const Text('Tap to edit your monthly baseline'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppDateUtils.formatRupees(salary),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.edit_outlined, size: 16),
                        ],
                      ),
                      onTap: _editBasicSalary,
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
                        AppDateUtils.formatRupees(baseBuffer),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.brandTeal,
                        ),
                      ),
                    ),
                    if (hiddenCount > 0)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.restore_outlined, size: 20),
                        title: Text('Restore Hidden Categories ($hiddenCount)'),
                        onTap: () async {
                          await optionsService.restoreHiddenDefaults();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Default categories restored!'),
                            ),
                          );
                        },
                      ),
                  ],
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
        ],
      ),
    );
  }
}
