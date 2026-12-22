import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_role.dart';

/// Fine-grained capabilities checked by screens and actions.
enum AppPermission {
  viewDashboard('View Dashboard & Diagrams'),
  manageMoney('Add / Edit Income & Expenses'),
  manageFixedBills('Manage Fixed Monthly Bills'),
  manageDailyLog('Add / Edit Daily Activities & Locations'),
  exportData('Export CSV / JSON Backup'),
  manageSettings('Edit Settings & Defaults'),

  /// Explicitly disabled in release/v1 (personal-only release).
  viewFamilyLedger('Family Shared Ledger (v2+)'),
  manageMembers('Manage Family Members (v2+)');

  const AppPermission(this.label);

  final String label;
}

/// Central role-and-permission controller.
///
/// Screens check `PermissionService.instance.can(AppPermission.xxx)` rather
/// than hard-coding role checks directly inside widgets.
class PermissionService {
  PermissionService._();

  static final PermissionService instance = PermissionService._();

  static const String _rolePrefsKey = 'v1_active_role';

  /// Release v1 feature gate: family modules remain hidden in v1.
  static const bool familyFeaturesEnabledInRelease = false;

  final ValueNotifier<AppRole> roleNotifier = ValueNotifier(AppRole.owner);

  static const Map<AppRole, Set<AppPermission>> _roleMatrix = {
    AppRole.owner: {
      AppPermission.viewDashboard,
      AppPermission.manageMoney,
      AppPermission.manageFixedBills,
      AppPermission.manageDailyLog,
      AppPermission.exportData,
      AppPermission.manageSettings,
      AppPermission.viewFamilyLedger,
      AppPermission.manageMembers,
    },
    AppRole.familyMember: {
      AppPermission.viewDashboard,
      AppPermission.manageMoney,
      AppPermission.manageDailyLog,
      AppPermission.viewFamilyLedger,
    },
    AppRole.viewer: {AppPermission.viewDashboard},
  };

  static const Set<AppPermission> _familyPermissions = {
    AppPermission.viewFamilyLedger,
    AppPermission.manageMembers,
  };

  AppRole get currentRole => roleNotifier.value;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedRoleId = prefs.getString(_rolePrefsKey);
    roleNotifier.value = AppRole.fromId(savedRoleId);
  }

  /// Returns whether [role] (defaults to [currentRole]) can perform [permission].
  bool can(
    AppPermission permission, {
    AppRole? role,
    bool familyEnabled = familyFeaturesEnabledInRelease,
  }) {
    if (!familyEnabled && _familyPermissions.contains(permission)) {
      return false;
    }
    final activeRole = role ?? currentRole;
    return _roleMatrix[activeRole]?.contains(permission) ?? false;
  }

  Future<void> setRole(AppRole role) async {
    roleNotifier.value = role;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_rolePrefsKey, role.id);
  }

  /// Synchronous override helper intended for unit/widget tests.
  @visibleForTesting
  void setRoleForTesting(AppRole role) {
    roleNotifier.value = role;
  }
}
