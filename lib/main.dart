import 'package:flutter/material.dart';

import 'core/db/app_database.dart';
import 'core/permissions/app_permissions.dart';
import 'core/services/app_lock_service.dart';
import 'core/services/auth_service.dart';
import 'core/services/custom_options_service.dart';
import 'core/services/salary_settings_service.dart';
import 'core/services/saving_365_reminder_service.dart';
import 'core/services/saving_365_service.dart';
import 'core/services/sync_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/pin_lock_screen.dart';
import 'features/daily_log/daily_log_controller.dart';
import 'features/fixed_bills/fixed_bills_controller.dart';
import 'features/money/money_controller.dart';
import 'features/shell/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    PermissionService.instance.init(),
    CustomOptionsService.instance.init(),
    ThemeController.instance.init(),
    SalarySettingsService.instance.init(),
    AppLockService.instance.init(),
    AuthService.instance.init(),
    SyncService.instance.init(),
    Saving365Service.instance.init(),
    Saving365ReminderService.instance.init(),
  ]);
  await AppDatabase.instance.init();
  await Future.wait([
    MoneyController.instance.loadMonth(),
    FixedBillsController.instance.loadBills(),
    DailyLogController.instance.loadMonth(),
  ]);
  await SyncService.instance.refreshPendingCount();
  runApp(const ManikuttiApp());
}

class ManikuttiApp extends StatelessWidget {
  const ManikuttiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        ThemeController.instance,
        AppLockService.instance,
      ]),
      builder: (context, _) {
        final isLocked = AppLockService.instance.isLocked;
        return MaterialApp(
          title: 'Manikutti v1',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeController.instance.themeMode,
          home: isLocked
              ? const PinLockScreen(isSetup: false)
              : const AppShell(),
        );
      },
    );
  }
}
