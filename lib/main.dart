import 'package:flutter/material.dart';

import 'core/db/app_database.dart';
import 'core/permissions/app_permissions.dart';
import 'core/services/auth_service.dart';
import 'core/services/custom_options_service.dart';
import 'core/services/sync_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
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
    AuthService.instance.init(),
    SyncService.instance.init(),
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
      listenable: ThemeController.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'Manikutti v1',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeController.instance.themeMode,
          home: const AppShell(),
        );
      },
    );
  }
}
