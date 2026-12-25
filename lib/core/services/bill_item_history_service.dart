import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/bill_item.dart';

/// Persists user-entered grocery & vegetable item names (including Malayalam
/// Unicode text) in SharedPreferences for quick reuse on future bills.
class BillItemHistoryService extends ChangeNotifier {
  BillItemHistoryService._();

  static final BillItemHistoryService instance = BillItemHistoryService._();

  static const String _prefsKey = 'v1_bill_saved_items';
  static const int maxItemsPerCategory = 60;

  Map<BillCategory, List<String>> _itemsByCategory = {};
  bool _loaded = false;

  bool get isLoaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    _itemsByCategory = _decode(raw);
    _loaded = true;
    notifyListeners();
  }

  /// Returns saved custom items for [category] ordered most-recently-used first.
  List<String> savedFor(BillCategory category) =>
      List<String>.unmodifiable(_itemsByCategory[category] ?? const []);

  /// Returns saved items first, followed by built-in suggestions (deduped),
  /// optionally filtered by [query].
  ({List<String> saved, List<String> builtIn}) suggestionsFor(
    BillCategory category, {
    String query = '',
  }) {
    final needle = query.trim().toLowerCase();
    final savedAll = _itemsByCategory[category] ?? const <String>[];
    final builtInAll = BillQuickCatalog.suggestions[category] ?? const [];

    bool matches(String item) =>
        needle.isEmpty || item.toLowerCase().contains(needle);

    final savedMatched = savedAll.where(matches).toList();
    final savedLower = savedAll.map((e) => e.trim().toLowerCase()).toSet();
    final builtInMatched = builtInAll
        .where(
          (e) => !savedLower.contains(e.trim().toLowerCase()) && matches(e),
        )
        .toList();

    return (saved: savedMatched, builtIn: builtInMatched);
  }

  /// Saves [name] under [category], moving it to the front if already present.
  Future<void> remember(BillCategory category, String name) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty) return;

    final list = List<String>.from(_itemsByCategory[category] ?? const []);
    final lower = cleaned.toLowerCase();
    list.removeWhere((existing) => existing.trim().toLowerCase() == lower);
    list.insert(0, cleaned);
    if (list.length > maxItemsPerCategory) {
      list.removeRange(maxItemsPerCategory, list.length);
    }

    _itemsByCategory = {..._itemsByCategory, category: list};
    _loaded = true;
    notifyListeners();
    await _persist();
  }

  /// Removes a saved item name (for cleaning up typos).
  Future<void> remove(BillCategory category, String name) async {
    final list = List<String>.from(_itemsByCategory[category] ?? const []);
    final lower = name.trim().toLowerCase();
    final beforeLen = list.length;
    list.removeWhere((existing) => existing.trim().toLowerCase() == lower);
    if (list.length == beforeLen) return;

    _itemsByCategory = {..._itemsByCategory, category: list};
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode({
      for (final entry in _itemsByCategory.entries) entry.key.name: entry.value,
    });
    await prefs.setString(_prefsKey, encoded);
  }

  Map<BillCategory, List<String>> _decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <BillCategory, List<String>>{};
      for (final entry in decoded.entries) {
        final category = BillCategory.fromName(entry.key);
        final values = (entry.value as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();
        if (values != null && values.isNotEmpty) {
          result[category] = values;
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _itemsByCategory = {};
    _loaded = false;
    notifyListeners();
  }
}
