import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/v1_defaults.dart';

/// All type/category groups that support custom "Other" options and hiding defaults.
enum OptionGroup {
  expenseCategory(
    'v1_custom_expense_categories',
    'v1_hidden_expense_categories',
  ),
  incomeKind('v1_custom_income_kinds', 'v1_hidden_income_kinds'),
  eventType('v1_custom_event_types', 'v1_hidden_event_types');

  const OptionGroup(this.prefsKey, this.hiddenPrefsKey);

  final String prefsKey;
  final String hiddenPrefsKey;
}

/// Offline-first store for user-defined options and hidden built-in defaults.
///
/// Every chip except `'Other'` shows an `x` button:
/// - Custom options are removed permanently from the list.
/// - Built-in defaults are hidden (and can be restored anytime in Settings).
class CustomOptionsService extends ChangeNotifier {
  CustomOptionsService._();

  static final CustomOptionsService instance = CustomOptionsService._();

  final Map<OptionGroup, List<String>> _custom = {
    for (final group in OptionGroup.values) group: <String>[],
  };
  final Map<OptionGroup, Set<String>> _hiddenDefaults = {
    for (final group in OptionGroup.values) group: <String>{},
  };

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    for (final group in OptionGroup.values) {
      final saved = prefs.getStringList(group.prefsKey) ?? const <String>[];
      _custom[group] = saved
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();

      final hidden =
          prefs.getStringList(group.hiddenPrefsKey) ?? const <String>[];
      _hiddenDefaults[group] = hidden
          .map((item) => item.trim().toLowerCase())
          .where((item) => item.isNotEmpty)
          .toSet();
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

  int get totalHiddenCount =>
      _hiddenDefaults.values.fold<int>(0, (sum, set) => sum + set.length);

  /// Returns visible defaults (excluding `'Other'`), followed by custom options,
  /// followed by `'Other'` at the end.
  List<String> optionsFor(OptionGroup group) {
    final hidden = _hiddenDefaults[group] ?? const <String>{};
    final base = defaultsFor(
      group,
    ).where((item) => item != 'Other' && !hidden.contains(item.toLowerCase()));
    final custom = _custom[group] ?? const <String>[];
    return [...base, ...custom, 'Other'];
  }

  bool isCustom(OptionGroup group, String value) {
    final lower = value.trim().toLowerCase();
    return (_custom[group] ?? const <String>[]).any(
      (item) => item.toLowerCase() == lower,
    );
  }

  /// Adds [rawValue] to [group] (or unhides it if it was a hidden default).
  /// Returns the normalized label to store on the record.
  Future<String> addCustom(OptionGroup group, String rawValue) async {
    final cleaned = rawValue.trim();
    if (cleaned.isEmpty) return 'Other';

    final lower = cleaned.toLowerCase();
    if (lower == 'other') return 'Other';

    final prefs = await SharedPreferences.getInstance();

    // If the user re-types a hidden default, restore it cleanly.
    final matchingDefault = defaultsFor(
      group,
    ).firstWhere((d) => d.toLowerCase() == lower, orElse: () => '');
    if (matchingDefault.isNotEmpty) {
      final hidden = Set<String>.from(_hiddenDefaults[group] ?? const {});
      if (hidden.remove(lower)) {
        _hiddenDefaults[group] = hidden;
        notifyListeners();
        await prefs.setStringList(group.hiddenPrefsKey, hidden.toList());
      }
      return matchingDefault;
    }

    // Reuse existing custom spelling if already present.
    for (final existing in _custom[group] ?? const <String>[]) {
      if (existing.toLowerCase() == lower) {
        return existing;
      }
    }

    final list = List<String>.from(_custom[group] ?? const <String>[]);
    list.add(cleaned);
    _custom[group] = list;
    notifyListeners();

    await prefs.setStringList(group.prefsKey, list);
    return cleaned;
  }

  /// Removes a custom option or hides a built-in default (`'Other'` cannot be removed).
  Future<void> removeOption(OptionGroup group, String value) async {
    final lower = value.trim().toLowerCase();
    if (lower.isEmpty || lower == 'other') return;

    if (isCustom(group, value)) {
      await removeCustom(group, value);
      return;
    }

    final hidden = Set<String>.from(_hiddenDefaults[group] ?? const {});
    if (!hidden.add(lower)) return;

    _hiddenDefaults[group] = hidden;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(group.hiddenPrefsKey, hidden.toList());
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

  Future<void> restoreHiddenDefaults() async {
    for (final group in OptionGroup.values) {
      _hiddenDefaults[group] = <String>{};
    }
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    for (final group in OptionGroup.values) {
      await prefs.remove(group.hiddenPrefsKey);
    }
  }

  /// Resets in-memory state cleanly for unit/widget tests.
  @visibleForTesting
  void resetForTesting() {
    for (final group in OptionGroup.values) {
      _custom[group] = <String>[];
      _hiddenDefaults[group] = <String>{};
    }
    notifyListeners();
  }
}
