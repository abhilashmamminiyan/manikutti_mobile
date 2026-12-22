import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/constants/v1_defaults.dart';
import 'package:manikutti_flutter/core/permissions/app_permissions.dart';
import 'package:manikutti_flutter/core/permissions/app_role.dart';
import 'package:manikutti_flutter/core/utils/date_utils.dart';

void main() {
  group('V1Defaults budget math', () {
    test('fixed bills sum to exactly ₹13,868', () {
      expect(V1Defaults.fixedBills.length, 5);
      expect(V1Defaults.totalFixedMonthly, 13868);
    });

    test('base buffer equals ₹15,000 - ₹13,868 = ₹1,132', () {
      expect(V1Defaults.basicSalary, 15000);
      expect(V1Defaults.monthlyBaseBuffer, 1132);
    });
  });

  group('PermissionService', () {
    final service = PermissionService.instance;

    tearDown(() {
      service.setRoleForTesting(AppRole.owner);
    });

    test('owner has personal v1 permissions and family is gated off', () {
      service.setRoleForTesting(AppRole.owner);
      expect(service.can(AppPermission.viewDashboard), isTrue);
      expect(service.can(AppPermission.manageMoney), isTrue);
      expect(service.can(AppPermission.manageFixedBills), isTrue);
      expect(service.can(AppPermission.manageDailyLog), isTrue);
      expect(service.can(AppPermission.exportData), isTrue);
      expect(service.can(AppPermission.manageSettings), isTrue);

      // Family features remain disabled in release/v1.
      expect(service.can(AppPermission.viewFamilyLedger), isFalse);
      expect(service.can(AppPermission.manageMembers), isFalse);

      // Ready to activate when family feature flag is turned on in v2+.
      expect(
        service.can(AppPermission.viewFamilyLedger, familyEnabled: true),
        isTrue,
      );
    });

    test('viewer role is strictly read-only', () {
      service.setRoleForTesting(AppRole.viewer);
      expect(service.can(AppPermission.viewDashboard), isTrue);
      expect(service.can(AppPermission.manageMoney), isFalse);
      expect(service.can(AppPermission.manageFixedBills), isFalse);
      expect(service.can(AppPermission.manageDailyLog), isFalse);
    });
  });

  group('AppDateUtils', () {
    test('stores timestamps as UTC ISO-8601', () {
      final localDate = DateTime(2027, 1, 1, 22, 30);
      final utcIso = AppDateUtils.toUtcIso(localDate);
      expect(utcIso.endsWith('Z'), isTrue);
      expect(AppDateUtils.fromUtcIso(utcIso), localDate);
    });

    test('formats rupees in INR style', () {
      expect(AppDateUtils.formatRupees(13868), '₹13,868');
      expect(AppDateUtils.formatRupees(1132), '₹1,132');
    });
  });
}
