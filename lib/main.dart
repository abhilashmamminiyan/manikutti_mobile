import 'package:flutter/material.dart';

import 'core/db/app_database.dart';
import 'core/permissions/app_permissions.dart';
import 'core/theme/app_theme.dart';
import 'features/money/money_controller.dart';
import 'features/shell/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PermissionService.instance.init();
  await AppDatabase.instance.init();
  await MoneyController.instance.loadMonth();
  runApp(const ManikuttiApp());
}

class ManikuttiApp extends StatelessWidget {
  const ManikuttiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Manikutti v1',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const AppShell(),
    );
  }
}
