import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/services/app_lock_service.dart';
import 'package:manikutti_flutter/core/services/salary_settings_service.dart';
import 'package:manikutti_flutter/features/auth/pin_lock_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLockService.instance.resetForTesting(skipSecureStorage: true);
    SalarySettingsService.instance.resetForTesting();
  });

  group('SalarySettingsService', () {
    test('defaults to ₹15,000 and persists updates', () async {
      final service = SalarySettingsService.instance;
      await service.init();
      expect(service.basicSalary, 15000);

      await service.setBasicSalary(18000);
      expect(service.basicSalary, 18000);

      service.resetForTesting();
      await service.init();
      expect(service.basicSalary, 18000);
    });
  });

  group('AppLockService & PinLockScreen', () {
    test(
      'supports setting, locking, verifying, and disabling 4-digit PIN',
      () async {
        final lock = AppLockService.instance;
        expect(lock.isLocked, isFalse);

        await lock.setPin('1234');
        expect(lock.isEnabled, isTrue);
        expect(lock.hasPin, isTrue);

        lock.lock();
        expect(lock.isLocked, isTrue);
        expect(lock.verifyPin('9999'), isFalse);
        expect(lock.isLocked, isTrue);
        expect(lock.verifyPin('1234'), isTrue);
        expect(lock.isLocked, isFalse);

        await lock.disableLock();
        expect(lock.isEnabled, isFalse);
        expect(lock.hasPin, isFalse);
      },
    );

    testWidgets('PinLockScreen rejects wrong PIN and unlocks on correct PIN', (
      tester,
    ) async {
      await AppLockService.instance.setPin('2027');
      AppLockService.instance.lock();

      await tester.pumpWidget(
        const MaterialApp(home: PinLockScreen(isSetup: false)),
      );

      // Wrong PIN: 1111
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('1'));
        await tester.pump();
      }
      expect(find.text('Wrong PIN. Try again.'), findsOneWidget);
      expect(AppLockService.instance.isLocked, isTrue);

      // Correct PIN: 2027
      for (final digit in ['2', '0', '2', '7']) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      expect(AppLockService.instance.isLocked, isFalse);
    });
  });
}
