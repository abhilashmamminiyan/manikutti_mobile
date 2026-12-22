import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/v1_defaults.dart';

/// All type/category groups that support custom "Other" options.
enum OptionGroup {
  expenseCategory('v1_custom_expense_categories'),
  incomeKind('v1_custom_income_kinds'),
  eventType('v1_custom_event_types');

  const OptionGroup(this.prefsKey);

  final String prefsKey;
}

/// Offline-first store for user-defined options added via "Other".
///
/// Custom entries persist in `SharedPreferences` and appear as selectable
/// chips with a delete `x` button across every form using that [OptionGroup].
class CustomOptionsService extends ChangeNotifier {
  CustomOptionsService._();

  static final CustomOptionsService instance = CustomOptionsService._();

  final Map<OptionGroup, List<String>> _custom = {
    for (final group in OptionGroup.values) group: <String>[],
  };

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    for (final group in OptionGroup.values) {
      final saved = prefs.getStringList(group.prefsKey) ?? const <String>[];
      _custom[group] = saved
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();
    }
    notifyListeners();
  }

  List<String> defaultsFor(OptionGroup group) {
    switch (group) {
      case OptionGroup.expenseCategory:
        return V1Defaults.expenseCategories;
      case OptionGroup.incomeKind:
        return V1Defaults.incomeKinds;
      case OptionGroup.eventType:
        return V1Defaults.eventTypes;
    }
  }

  List<String> customFor(OptionGroup group) =>
      List.unmodifiable(_custom[group] ?? const <String>[]);

  /// Returns defaults (excluding `'Other'`), followed by custom options,
  /// followed by `'Other'` at the end.
  List<String> optionsFor(OptionGroup group) {
    final base = defaultsFor(group).where((item) => item != 'Other');
    final custom = _custom[group] ?? const <String>[];
    return [...base, ...custom, 'Other'];
  }

  bool isCustom(OptionGroup group, String value) {
    final lower = value.trim().toLowerCase();
    return (_custom[group] ?? const <String>[]).any(
      (item) => item.toLowerCase() == lower,
    );
  }

  /// Adds [rawValue] to [group] if valid & not a duplicate.
  /// Returns the normalized label to store on the record.
  Future<String> addCustom(OptionGroup group, String rawValue) async {
    final cleaned = rawValue.trim();
    if (cleaned.isEmpty) return 'Other';

    final lower = cleaned.toLowerCase();
    if (lower == 'other') return 'Other';

    // Reuse existing default or custom spelling if already present.
    for (final existing in optionsFor(group)) {
      if (existing.toLowerCase() == lower) {
        return existing;
      }
    }

    final list = List<String>.from(_custom[group] ?? const <String>[]);
    list.add(cleaned);
    _custom[group] = list;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(group.prefsKey, list);
    return cleaned;
  }

  Future<void> removeCustom(OptionGroup group, String value) async {
    final list = List<String>.from(_custom[group] ?? const <String>[]);
    final lower = value.trim().toLowerCase();
    final before = list.length;
    list.removeWhere((item) => item.toLowerCase() == lower);
    if (list.length == before) return;

    _custom[group] = list;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(group.prefsKey, list);
  }

  /// Resets in-memory state cleanly for unit/widget tests.
  @visibleForTesting
  void resetForTesting() {
    for (final group in OptionGroup.values) {
      _custom[group] = <String>[];
    }
    notifyListeners();
  }
}
