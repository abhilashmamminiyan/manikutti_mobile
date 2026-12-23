import 'package:flutter/foundation.dart';

import '../../core/db/app_database.dart';
import '../../core/models/fixed_bill.dart';
import '../../core/models/transaction_entry.dart';
import '../../core/services/sync_service.dart';
import '../../core/utils/date_utils.dart';
import '../money/money_controller.dart';

abstract class FixedBillRepository {
  Future<List<FixedBill>> getAll();
  Future<void> upsert(FixedBill bill);
  Future<void> delete(String id);
}

class SqliteFixedBillRepository implements FixedBillRepository {
  SqliteFixedBillRepository(this._db);

  final AppDatabase _db;

  @override
  Future<List<FixedBill>> getAll() => _db.getFixedBills();

  @override
  Future<void> upsert(FixedBill bill) => _db.upsertFixedBill(bill);

  @override
  Future<void> delete(String id) => _db.deleteFixedBill(id);
}

/// Summary of how many monthly fixed bills are paid for a given month.
class FixedBillsProgress {
  const FixedBillsProgress({
    required this.totalCount,
    required this.paidCount,
    required this.totalExpected,
    required this.totalPaid,
    required this.paidTransactionByBillId,
  });

  final int totalCount;
  final int paidCount;
  final double totalExpected;
  final double totalPaid;
  final Map<String, TransactionEntry> paidTransactionByBillId;

  double get ratio =>
      totalExpected <= 0 ? 0 : (totalPaid / totalExpected).clamp(0.0, 1.0);

  double get remaining =>
      (totalExpected - totalPaid).clamp(0.0, double.infinity);

  bool isPaid(String billId) => paidTransactionByBillId.containsKey(billId);

  factory FixedBillsProgress.compute(
    List<FixedBill> bills,
    List<TransactionEntry> monthTransactions,
  ) {
    final activeBills = bills.where((b) => b.isActive).toList();
    final activeIds = activeBills.map((b) => b.id).toSet();
    final paidMap = <String, TransactionEntry>{};

    for (final tx in monthTransactions) {
      final billId = tx.fixedBillId;
      if (tx.isExpense && billId != null && activeIds.contains(billId)) {
        paidMap[billId] = tx;
      }
    }

    final expected = activeBills.fold<double>(
      0,
      (sum, bill) => sum + bill.defaultAmount,
    );
    final paid = activeBills
        .where((b) => paidMap.containsKey(b.id))
        .fold<double>(0, (sum, b) => sum + (paidMap[b.id]?.amount ?? 0));

    return FixedBillsProgress(
      totalCount: activeBills.length,
      paidCount: paidMap.length,
      totalExpected: expected,
      totalPaid: paid,
      paidTransactionByBillId: paidMap,
    );
  }
}

/// Reactive controller for monthly fixed bills (₹13,868 pre-seeded).
class FixedBillsController extends ChangeNotifier {
  FixedBillsController({FixedBillRepository? repository})
    : _repository =
          repository ?? SqliteFixedBillRepository(AppDatabase.instance);

  static final FixedBillsController instance = FixedBillsController();

  FixedBillRepository _repository;

  List<FixedBill> _bills = const [];
  bool _isLoading = false;
  String? _error;

  List<FixedBill> get bills => _bills;
  List<FixedBill> get activeBills => _bills.where((b) => b.isActive).toList();
  bool get isLoading => _isLoading;
  String? get error => _error;

  @visibleForTesting
  void useRepositoryForTesting(FixedBillRepository repository) {
    _repository = repository;
  }

  Future<void> loadBills() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final list = await _repository.getAll();
      list.sort((a, b) {
        final dayCompare = a.dueDay.compareTo(b.dueDay);
        return dayCompare != 0 ? dayCompare : a.title.compareTo(b.title);
      });
      _bills = list;
    } catch (e) {
      _error = 'Could not load fixed bills: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveBill(FixedBill bill) async {
    await _repository.upsert(bill);
    await loadBills();
    SyncService.instance.triggerAutoSync();
  }

  Future<void> deleteBill(String id) async {
    await _repository.delete(id);
    await loadBills();
    await SyncService.instance.queueDelete('fixedBills', id);
  }

  /// Logs a linked expense transaction for [bill] in the selected month.
  Future<void> markBillPaid({
    required FixedBill bill,
    required String paymentMode,
    required double amount,
    required DateTime date,
  }) async {
    final tx = TransactionEntry(
      id: MoneyController.generateId(),
      dateUtc: AppDateUtils.toUtcIso(date),
      type: 'expense',
      paymentMode: paymentMode,
      amount: amount,
      category: bill.category,
      note: bill.title,
      fixedBillId: bill.id,
      synced: 0,
    );
    await MoneyController.instance.addTransaction(tx);
    notifyListeners();
  }

  /// Undoes a paid fixed bill for the month by deleting its linked transaction.
  Future<void> unmarkBillPaid(TransactionEntry linkedTx) async {
    await MoneyController.instance.deleteTransaction(linkedTx.id);
    notifyListeners();
  }

  static String generateId() {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    return 'bill_$now';
  }
}
