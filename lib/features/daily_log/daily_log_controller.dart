import 'package:flutter/foundation.dart';

import '../../core/db/app_database.dart';
import '../../core/models/daily_log_entry.dart';
import '../../core/services/sync_service.dart';
import '../../core/utils/date_utils.dart';

abstract class DailyLogRepository {
  Future<List<DailyLogEntry>> getForMonth(String monthKey);
  Future<void> insert(DailyLogEntry entry);
  Future<void> update(DailyLogEntry entry);
  Future<void> delete(String id);
}

class SqliteDailyLogRepository implements DailyLogRepository {
  SqliteDailyLogRepository(this._db);

  final AppDatabase _db;

  @override
  Future<List<DailyLogEntry>> getForMonth(String monthKey) =>
      _db.getDailyLogsForMonth(monthKey);

  @override
  Future<void> insert(DailyLogEntry entry) => _db.insertDailyLog(entry);

  @override
  Future<void> update(DailyLogEntry entry) => _db.updateDailyLog(entry);

  @override
  Future<void> delete(String id) => _db.deleteDailyLog(id);
}

/// Pure filter helper for daily diary entries.
List<DailyLogEntry> filterDailyLogs(
  List<DailyLogEntry> entries, {
  int? dayOfMonth,
  String? eventTypeFilter,
  String searchQuery = '',
}) {
  final query = searchQuery.trim().toLowerCase();

  return entries.where((entry) {
    final local = AppDateUtils.fromUtcIso(entry.dateUtc);
    if (dayOfMonth != null && local.day != dayOfMonth) return false;
    if (eventTypeFilter != null && entry.eventType != eventTypeFilter) {
      return false;
    }
    if (query.isNotEmpty) {
      final haystack = [
        entry.activityTitle,
        entry.eventType,
        entry.location,
        entry.note,
      ].join(' ').toLowerCase();
      if (!haystack.contains(query)) return false;
    }
    return true;
  }).toList();
}

/// Reactive controller for 2027 everyday activities, events & locations.
class DailyLogController extends ChangeNotifier {
  DailyLogController({DailyLogRepository? repository})
    : _repository =
          repository ?? SqliteDailyLogRepository(AppDatabase.instance);

  static final DailyLogController instance = DailyLogController();

  DailyLogRepository _repository;

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  int? _selectedDay;
  String? _eventTypeFilter;
  String _searchQuery = '';
  List<DailyLogEntry> _entries = const [];
  bool _isLoading = false;
  String? _error;

  DateTime get selectedMonth => _selectedMonth;
  String get selectedMonthKey => AppDateUtils.monthKey(_selectedMonth);
  int? get selectedDay => _selectedDay;
  String? get eventTypeFilter => _eventTypeFilter;
  String get searchQuery => _searchQuery;
  List<DailyLogEntry> get entries => _entries;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Filtered list matching selected day (or all days), event type, and search.
  List<DailyLogEntry> get filteredEntries => filterDailyLogs(
    _entries,
    dayOfMonth: _selectedDay,
    eventTypeFilter: _eventTypeFilter,
    searchQuery: _searchQuery,
  );

  /// Set of local day numbers (`1..31`) that have at least one activity logged.
  Set<int> get loggedDays => _entries
      .map((entry) => AppDateUtils.fromUtcIso(entry.dateUtc).day)
      .toSet();

  /// Unique non-empty locations visited during the selected month.
  Set<String> get uniqueLocations => _entries
      .map((entry) => entry.location.trim())
      .where((loc) => loc.isNotEmpty)
      .toSet();

  int get daysInSelectedMonth =>
      DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;

  @visibleForTesting
  void useRepositoryForTesting(DailyLogRepository repository) {
    _repository = repository;
  }

  Future<void> loadMonth([DateTime? month]) async {
    if (month != null) {
      _selectedMonth = DateTime(month.year, month.month);
      if (_selectedDay != null && _selectedDay! > daysInSelectedMonth) {
        _selectedDay = null;
      }
    }
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final list = await _repository.getForMonth(selectedMonthKey);
      list.sort((a, b) => b.dateUtc.compareTo(a.dateUtc));
      _entries = list;
    } catch (e) {
      _error = 'Could not load diary entries: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> previousMonth() =>
      loadMonth(DateTime(_selectedMonth.year, _selectedMonth.month - 1));

  Future<void> nextMonth() =>
      loadMonth(DateTime(_selectedMonth.year, _selectedMonth.month + 1));

  void selectDay(int? day) {
    _selectedDay = (_selectedDay == day) ? null : day;
    notifyListeners();
  }

  void setEventTypeFilter(String? eventType) {
    _eventTypeFilter = (_eventTypeFilter == eventType) ? null : eventType;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void clearFilters() {
    _selectedDay = null;
    _eventTypeFilter = null;
    _searchQuery = '';
    notifyListeners();
  }

  Future<void> addLog(DailyLogEntry entry) async {
    await _repository.insert(entry);
    await loadMonth(AppDateUtils.fromUtcIso(entry.dateUtc));
    SyncService.instance.triggerAutoSync();
  }

  Future<void> updateLog(DailyLogEntry entry) async {
    await _repository.update(entry);
    await loadMonth(AppDateUtils.fromUtcIso(entry.dateUtc));
    SyncService.instance.triggerAutoSync();
  }

  Future<void> deleteLog(String id) async {
    await _repository.delete(id);
    await loadMonth();
    await SyncService.instance.queueDelete('dailyLogs', id);
  }

  static String generateId() {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    return 'log_$now';
  }
}
