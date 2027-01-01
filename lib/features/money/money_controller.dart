import 'package:flutter/foundation.dart';

import '../../core/db/app_database.dart';
import '../../core/models/transaction_entry.dart';
import '../../core/services/sync_service.dart';
import '../../core/utils/date_utils.dart';

/// Filter options for the Money tab.
enum MoneyTypeFilter { all, income, expense }

/// Monthly income vs. expense summary with per-mode (Cash / Online) balance.
class MonthlySummary {
  const MonthlySummary({
    required this.totalIncome,
    required this.salaryIncome,
    required this.bonusIncome,
    required this.otherIncome,
    required this.totalExpense,
    required this.cashIncome,
    required this.onlineIncome,
    required this.cashSpent,
    required this.onlineSpent,
    required this.expenseByCategory,
  });

  static const MonthlySummary empty = MonthlySummary(
    totalIncome: 0,
    salaryIncome: 0,
    bonusIncome: 0,
    otherIncome: 0,
    totalExpense: 0,
    cashIncome: 0,
    onlineIncome: 0,
    cashSpent: 0,
    onlineSpent: 0,
    expenseByCategory: {},
  );

  final double totalIncome;
  final double salaryIncome;
  final double bonusIncome;
  final double otherIncome;
  final double totalExpense;
  final double cashIncome;
  final double onlineIncome;
  final double cashSpent;
  final double onlineSpent;
  final Map<String, double> expenseByCategory;

  double get net => totalIncome - totalExpense;
  double get cashBalance => cashIncome - cashSpent;
  double get onlineBalance => onlineIncome - onlineSpent;
  double get cashSpentRatio => cashIncome > 0 ? cashSpent / cashIncome : 0;
  double get onlineSpentRatio =>
      onlineIncome > 0 ? onlineSpent / onlineIncome : 0;

  factory MonthlySummary.fromEntries(List<TransactionEntry> entries) {
    double salary = 0;
    double bonus = 0;
    double otherInc = 0;
    double expense = 0;
    double cashIn = 0;
    double onlineIn = 0;
    double cash = 0;
    double online = 0;
    final byCategory = <String, double>{};

    for (final entry in entries) {
      if (entry.isIncome) {
        if (entry.isCash) {
          cashIn += entry.amount;
        } else {
          onlineIn += entry.amount;
        }
        if (entry.isSalary) {
          salary += entry.amount;
        } else if (entry.isBonus) {
          bonus += entry.amount;
        } else {
          otherInc += entry.amount;
        }
      } else {
        expense += entry.amount;
        if (entry.isCash) {
          cash += entry.amount;
        } else {
          online += entry.amount;
        }
        byCategory[entry.category] =
            (byCategory[entry.category] ?? 0) + entry.amount;
      }
    }

    final sortedEntries = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return MonthlySummary(
      totalIncome: salary + bonus + otherInc,
      salaryIncome: salary,
      bonusIncome: bonus,
      otherIncome: otherInc,
      totalExpense: expense,
      cashIncome: cashIn,
      onlineIncome: onlineIn,
      cashSpent: cash,
      onlineSpent: online,
      expenseByCategory: Map<String, double>.fromEntries(sortedEntries),
    );
  }
}

/// Pure filter helper used by both the UI and unit tests.
List<TransactionEntry> filterTransactions(
  List<TransactionEntry> entries, {
  MoneyTypeFilter typeFilter = MoneyTypeFilter.all,
  String? modeFilter,
  String? categoryFilter,
  String searchQuery = '',
}) {
  final query = searchQuery.trim().toLowerCase();

  return entries.where((entry) {
    if (typeFilter == MoneyTypeFilter.income && !entry.isIncome) return false;
    if (typeFilter == MoneyTypeFilter.expense && !entry.isExpense) return false;
    if (modeFilter != null && entry.paymentMode != modeFilter) return false;
    if (categoryFilter != null && entry.category != categoryFilter) {
      return false;
    }
    if (query.isNotEmpty) {
      final haystack = [
        entry.note,
        entry.category,
        entry.incomeKind ?? '',
        entry.location,
        entry.paymentMode,
      ].join(' ').toLowerCase();
      if (!haystack.contains(query)) return false;
    }
    return true;
  }).toList();
}

/// Lightweight storage interface so unit/widget tests can inject an in-memory store.
abstract class TransactionRepository {
  Future<List<TransactionEntry>> getForMonth(String monthKey);
  Future<void> insert(TransactionEntry entry);
  Future<void> update(TransactionEntry entry);
  Future<void> delete(String id);
}

class SqliteTransactionRepository implements TransactionRepository {
  SqliteTransactionRepository(this._db);

  final AppDatabase _db;

  @override
  Future<List<TransactionEntry>> getForMonth(String monthKey) =>
      _db.getTransactionsForMonth(monthKey);

  @override
  Future<void> insert(TransactionEntry entry) => _db.insertTransaction(entry);

  @override
  Future<void> update(TransactionEntry entry) => _db.updateTransaction(entry);

  @override
  Future<void> delete(String id) => _db.deleteTransaction(id);
}

/// Central reactive controller for monthly income & expense records.
class MoneyController extends ChangeNotifier {
  MoneyController({TransactionRepository? repository})
    : _repository =
          repository ?? SqliteTransactionRepository(AppDatabase.instance);

  static final MoneyController instance = MoneyController();

  TransactionRepository _repository;

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  List<TransactionEntry> _entries = const [];
  MonthlySummary _summary = MonthlySummary.empty;
  bool _isLoading = false;
  String? _error;

  MoneyTypeFilter _typeFilter = MoneyTypeFilter.all;
  String? _modeFilter;
  String? _categoryFilter;
  String _searchQuery = '';

  DateTime get selectedMonth => _selectedMonth;
  String get selectedMonthKey => AppDateUtils.monthKey(_selectedMonth);
  List<TransactionEntry> get entries => _entries;
  MonthlySummary get summary => _summary;
  bool get isLoading => _isLoading;
  String? get error => _error;

  MoneyTypeFilter get typeFilter => _typeFilter;
  String? get modeFilter => _modeFilter;
  String? get categoryFilter => _categoryFilter;
  String get searchQuery => _searchQuery;

  List<TransactionEntry> get filteredEntries => filterTransactions(
    _entries,
    typeFilter: _typeFilter,
    modeFilter: _modeFilter,
    categoryFilter: _categoryFilter,
    searchQuery: _searchQuery,
  );

  /// Categories actually present in this month's expenses (for filter chips).
  List<String> get activeExpenseCategories =>
      _summary.expenseByCategory.keys.toList();

  @visibleForTesting
  void useRepositoryForTesting(TransactionRepository repository) {
    _repository = repository;
  }

  Future<void> loadMonth([DateTime? month]) async {
    if (month != null) {
      _selectedMonth = DateTime(month.year, month.month);
    }
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final list = await _repository.getForMonth(selectedMonthKey);
      list.sort((a, b) => b.dateUtc.compareTo(a.dateUtc));
      _entries = list;
      _summary = MonthlySummary.fromEntries(list);
      if (_categoryFilter != null &&
          !activeExpenseCategories.contains(_categoryFilter)) {
        _categoryFilter = null;
      }
    } catch (e) {
      _error = 'Could not load transactions: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> previousMonth() =>
      loadMonth(DateTime(_selectedMonth.year, _selectedMonth.month - 1));

  Future<void> nextMonth() =>
      loadMonth(DateTime(_selectedMonth.year, _selectedMonth.month + 1));

  void setTypeFilter(MoneyTypeFilter filter) {
    _typeFilter = filter;
    if (filter == MoneyTypeFilter.income) {
      _categoryFilter = null;
    }
    notifyListeners();
  }

  void setModeFilter(String? mode) {
    _modeFilter = (_modeFilter == mode) ? null : mode;
    notifyListeners();
  }

  void setCategoryFilter(String? category) {
    _categoryFilter = (_categoryFilter == category) ? null : category;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void clearFilters() {
    _typeFilter = MoneyTypeFilter.all;
    _modeFilter = null;
    _categoryFilter = null;
    _searchQuery = '';
    notifyListeners();
  }

  Future<void> addTransaction(TransactionEntry entry) async {
    await _repository.insert(entry);
    await loadMonth(AppDateUtils.fromUtcIso(entry.dateUtc));
    SyncService.instance.triggerAutoSync();
  }

  Future<void> updateTransaction(TransactionEntry entry) async {
    await _repository.update(entry);
    await loadMonth(AppDateUtils.fromUtcIso(entry.dateUtc));
    SyncService.instance.triggerAutoSync();
  }

  Future<void> deleteTransaction(String id) async {
    await _repository.delete(id);
    await loadMonth();
    await SyncService.instance.queueDelete('transactions', id);
  }

  /// Simple collision-resistant client ID (no extra uuid dependency needed).
  static String generateId() {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    return 'tx_$now';
  }
}
