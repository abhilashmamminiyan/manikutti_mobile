import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/saving_365_models.dart';
import '../utils/date_utils.dart';
import 'sync_service.dart';

/// Offline-first persistence & sync state for the Saving 365 Challenge.
///
/// Stores ticks locally in `SharedPreferences` immediately with UTC timestamps
/// (`.toUtc().toIso8601String()`), then triggers non-blocking sync to the
/// `Saving_365_2027` tab on Google Sheets via [SyncService].
class Saving365Service extends ChangeNotifier {
  Saving365Service._();

  static final Saving365Service instance = Saving365Service._();

  static const String _ticksKey = 'v1_saving_365_ticks_2027';
  static const String _salaryDayKey = 'v1_saving_365_salary_day';
  static const String _balanceOverrideKey = 'v1_saving_365_balance_override';

  final Map<int, Saving365Tick> _ticks = {};
  int _year = Saving365Constants.defaultYear;
  int _salaryDay = Saving365Constants.defaultSalaryDay;
  double? _balanceOverride;

  int get year => _year;
  int get salaryDay => _salaryDay;
  double? get balanceOverride => _balanceOverride;

  Map<int, Saving365Tick> get ticks => Map.unmodifiable(_ticks);

  List<Saving365Tick> get unsyncedTicks =>
      _ticks.values.where((tick) => !tick.synced).toList();

  Saving365Summary summary({DateTime? now}) =>
      Saving365Summary.compute(_ticks, year: _year, now: now);

  bool isTicked(int amount) => _ticks.containsKey(amount);

  Saving365Tick? getTick(int amount) => _ticks[amount];

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _salaryDay =
        (prefs.getInt(_salaryDayKey) ?? Saving365Constants.defaultSalaryDay)
            .clamp(1, 28);
    _balanceOverride = prefs.getDouble(_balanceOverrideKey);

    _ticks.clear();
    final raw = prefs.getString(_ticksKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _year =
            (decoded['year'] as num?)?.toInt() ??
            Saving365Constants.defaultYear;
        final list = (decoded['ticks'] as List?) ?? const [];
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            final tick = Saving365Tick.fromJson(item);
            if (tick != null) {
              _ticks[tick.amount] = tick;
            }
          }
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      'year': _year,
      'ticks': _ticks.values.map((t) => t.toJson()).toList(),
    };
    await prefs.setString(_ticksKey, jsonEncode(payload));
  }

  Future<void> setSalaryDay(int day) async {
    final clamped = day.clamp(1, 28);
    if (_salaryDay == clamped) return;
    _salaryDay = clamped;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_salaryDayKey, clamped);
  }

  /// Optional manual available balance override. Pass `null` to use live Money net.
  Future<void> setBalanceOverride(double? amount) async {
    _balanceOverride = amount;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (amount == null) {
      await prefs.remove(_balanceOverrideKey);
    } else {
      await prefs.setDouble(_balanceOverrideKey, amount);
    }
  }

  /// Ticks [amount] as saved with a UTC timestamp, persists locally, and
  /// triggers background Google Sheets sync.
  Future<Saving365Tick> tickAmount(
    int amount, {
    String note = '',
    DateTime? savedAt,
    bool syncRemote = true,
  }) async {
    if (amount < 1 || amount > Saving365Constants.totalDays) {
      throw ArgumentError.value(amount, 'amount', 'Must be between 1 and 365');
    }
    final tick = Saving365Tick(
      year: _year,
      amount: amount,
      savedDateUtc: AppDateUtils.toUtcIso(savedAt ?? DateTime.now()),
      note: note,
      synced: false,
    );
    _ticks[amount] = tick;
    await _persist();
    notifyListeners();
    if (syncRemote) {
      SyncService.instance.triggerAutoSync();
    }
    return tick;
  }

  /// Unticks [amount] locally and queues a remote deletion so it stays removed
  /// on Google Sheets during the next sync.
  Future<Saving365Tick?> untickAmount(
    int amount, {
    bool syncRemote = true,
  }) async {
    final removed = _ticks.remove(amount);
    if (removed == null) return null;
    await _persist();
    notifyListeners();
    if (syncRemote) {
      await SyncService.instance.queueDelete('saving365', removed.id);
    }
    return removed;
  }

  /// Updates just the note for an existing ticked amount.
  Future<void> updateNote(
    int amount,
    String note, {
    bool syncRemote = true,
  }) async {
    final existing = _ticks[amount];
    if (existing == null) return;
    _ticks[amount] = existing.copyWith(note: note, synced: false);
    await _persist();
    notifyListeners();
    if (syncRemote) {
      SyncService.instance.triggerAutoSync();
    }
  }

  /// Ticks multiple amounts at once (used for Salary-Day batch picks).
  Future<List<int>> tickMultiple(
    Iterable<int> amounts, {
    DateTime? savedAt,
    bool syncRemote = true,
  }) async {
    final nowUtc = AppDateUtils.toUtcIso(savedAt ?? DateTime.now());
    final added = <int>[];
    for (final amount in amounts) {
      if (amount < 1 || amount > Saving365Constants.totalDays) continue;
      if (_ticks.containsKey(amount)) continue;
      _ticks[amount] = Saving365Tick(
        year: _year,
        amount: amount,
        savedDateUtc: nowUtc,
        synced: false,
      );
      added.add(amount);
    }
    if (added.isNotEmpty) {
      await _persist();
      notifyListeners();
      if (syncRemote) {
        SyncService.instance.triggerAutoSync();
      }
    }
    return added;
  }

  /// Restores a previously removed tick (used by Undo SnackBar).
  Future<void> restoreTick(Saving365Tick tick, {bool syncRemote = true}) async {
    _ticks[tick.amount] = tick.copyWith(synced: false);
    await _persist();
    notifyListeners();
    if (syncRemote) {
      SyncService.instance.triggerAutoSync();
    }
  }

  /// Marks pushed ticks as synced after a successful `POST /api/sheets/v1-sync`.
  Future<void> markSynced(List<String> ids) async {
    if (ids.isEmpty) return;
    final idSet = ids.toSet();
    var changed = false;
    for (final entry in _ticks.entries.toList()) {
      if (idSet.contains(entry.value.id) && !entry.value.synced) {
        _ticks[entry.key] = entry.value.copyWith(synced: true);
        changed = true;
      }
    }
    if (changed) {
      await _persist();
      notifyListeners();
    }
  }

  /// Merges remote ticks pulled from Google Sheets without overwriting pending
  /// local changes or resurrecting pending offline deletes.
  Future<void> mergeRemoteTicks(
    List<Saving365Tick> remoteTicks, {
    Set<String> pendingDeleteIds = const {},
  }) async {
    var changed = false;
    for (final remote in remoteTicks) {
      if (remote.year != _year) continue;
      if (pendingDeleteIds.contains(remote.id)) continue;
      final local = _ticks[remote.amount];
      if (local != null && !local.synced) continue;
      _ticks[remote.amount] = remote.copyWith(synced: true);
      changed = true;
    }
    if (changed) {
      await _persist();
      notifyListeners();
    }
  }

  @visibleForTesting
  void resetForTesting({
    int year = Saving365Constants.defaultYear,
    int salaryDay = Saving365Constants.defaultSalaryDay,
  }) {
    _year = year;
    _salaryDay = salaryDay;
    _balanceOverride = null;
    _ticks.clear();
    notifyListeners();
  }
}
