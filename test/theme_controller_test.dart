import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/theme/theme_controller.dart';
import 'package:manikutti_flutter/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ThemeController.instance.resetForTesting();
  });

  test('ThemeController persists theme selection across reloads', () async {
    final controller = ThemeController.instance;
    await controller.init();
    expect(controller.themeMode, ThemeMode.system);

    await controller.setThemeMode(ThemeMode.dark);
    expect(controller.themeMode, ThemeMode.dark);

    controller.resetForTesting();
    await controller.init();
    expect(controller.themeMode, ThemeMode.dark);

    await controller.setThemeMode(ThemeMode.light);
    controller.resetForTesting();
    await controller.init();
    expect(controller.themeMode, ThemeMode.light);
  });

  testWidgets('SettingsScreen switches between System, Light, and Dark', (
    tester,
  ) async {
    final controller = ThemeController.instance;
    await controller.init();

    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));

    await tester.drag(find.byType(ListView), const Offset(0, -450));
    await tester.pumpAndSettle();

    expect(find.text('Theme Mode'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(controller.themeMode, ThemeMode.dark);

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(controller.themeMode, ThemeMode.light);
  });
}
