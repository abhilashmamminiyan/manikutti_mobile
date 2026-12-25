import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/bill_item.dart';

/// Persists the editable Manikutti receipt header locally in SharedPreferences
/// so users don't have to re-type store name, phone, address, or footer text.
class BillHeaderService extends ChangeNotifier {
  BillHeaderService._();

  static final BillHeaderService instance = BillHeaderService._();

  static const String _prefsKey = 'v1_bill_header_config';

  BillHeaderConfig _config = const BillHeaderConfig();
  bool _loaded = false;

  BillHeaderConfig get config => _config;
  bool get isLoaded => _loaded;

  Future<BillHeaderConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    _config = BillHeaderConfig.fromJsonString(prefs.getString(_prefsKey));
    _loaded = true;
    notifyListeners();
    return _config;
  }

  Future<void> save(BillHeaderConfig next) async {
    _config = next;
    _loaded = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, next.toJsonString());
  }

  Future<void> resetToDefault() => save(const BillHeaderConfig());

  @visibleForTesting
  void setForTesting(BillHeaderConfig next) {
    _config = next;
    _loaded = true;
    notifyListeners();
  }
}
