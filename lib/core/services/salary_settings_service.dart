import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/v1_defaults.dart';

/// Persisted editable basic monthly salary default (defaults to ₹15,000).
class SalarySettingsService extends ChangeNotifier {
  SalarySettingsService._();

  static final SalarySettingsService instance = SalarySettingsService._();

  static const String _prefsKey = 'v1_basic_salary';

  double _basicSalary = V1Defaults.basicSalary;

  double get basicSalary => _basicSalary;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getDouble(_prefsKey);
    if (saved != null && saved > 0) {
      _basicSalary = saved;
    } else {
      _basicSalary = V1Defaults.basicSalary;
    }
    notifyListeners();
  }

  Future<void> setBasicSalary(double amount) async {
    if (amount <= 0) return;
    _basicSalary = amount;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefsKey, amount);
  }

  @visibleForTesting
  void resetForTesting([double amount = V1Defaults.basicSalary]) {
    _basicSalary = amount;
    notifyListeners();
  }
}
