import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/models/daily_log_entry.dart';
import 'package:manikutti_flutter/core/models/fixed_bill.dart';
import 'package:manikutti_flutter/core/models/transaction_entry.dart';
import 'package:manikutti_flutter/core/utils/date_utils.dart';
import 'package:manikutti_flutter/features/money/money_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryTransactionRepo implements TransactionRepository {
  final List<TransactionEntry> items = [];

  @override
  Future<List<TransactionEntry>> getForMonth(String monthKey) async =>
      items.where((e) => e.monthKey == monthKey).toList();

  @override
  Future<void> insert(TransactionEntry entry) async {
    items.removeWhere((e) => e.id == entry.id);
    items.add(entry.copyWith(synced: 0));
  }

  @override
  Future<void> update(TransactionEntry entry) async {
    final idx = items.indexWhere((e) => e.id == entry.id);
    if (idx >= 0) {
      items[idx] = entry.copyWith(synced: 0);
    }
  }

  @override
  Future<void> delete(String id) async {
    items.removeWhere((e) => e.id == id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Model serialization round-trips', () {
    test('TransactionEntry toMap/fromMap preserves all fields', () {
      final entry = TransactionEntry(
        id: 'tx_1',
        dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 5, 9, 30)),
        type: 'expense',
        paymentMode: 'Cash',
        amount: 200,
        category: 'Travel & Petrol',
        note: 'Petrol for visit',
        location: 'Kozhikode',
        fixedBillId: 'fixed_visit_petrol',
        synced: 0,
      );

      final restored = TransactionEntry.fromMap(entry.toMap());
      expect(restored.id, entry.id);
      expect(restored.dateUtc, entry.dateUtc);
      expect(restored.type, 'expense');
      expect(restored.paymentMode, 'Cash');
      expect(restored.amount, 200);
      expect(restored.category, 'Travel & Petrol');
      expect(restored.note, 'Petrol for visit');
      expect(restored.location, 'Kozhikode');
      expect(restored.fixedBillId, 'fixed_visit_petrol');
      expect(restored.isCash, isTrue);
      expect(restored.isExpense, isTrue);
    });

    test('FixedBill and DailyLogEntry round-trip cleanly', () {
      const bill = FixedBill(
        id: 'fixed_home_loan',
        title: 'Home Loan',
        defaultAmount: 12500,
        category: 'Home Loan',
        dueDay: 5,
      );
      expect(FixedBill.fromMap(bill.toMap()).defaultAmount, 12500);

      final log = DailyLogEntry(
        id: 'log_1',
        dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 1)),
        activityTitle: 'Visited GF',
        eventType: 'Visit',
        location: 'Kochi',
      );
      final restoredLog = DailyLogEntry.fromMap(log.toMap());
      expect(restoredLog.activityTitle, 'Visited GF');
      expect(restoredLog.location, 'Kochi');
    });
  });

  group('MonthlySummary & filtering', () {
    final jan2027 = [
      TransactionEntry(
        id: '1',
        dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 1, 10)),
        type: 'income',
        incomeKind: 'Salary',
        paymentMode: 'Online',
        amount: 15000,
        category: 'Salary',
        note: 'Jan basic salary',
      ),
      TransactionEntry(
        id: '2',
        dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 10, 12)),
        type: 'income',
        incomeKind: 'Project Bonus',
        paymentMode: 'Online',
        amount: 5000,
        category: 'Project Bonus',
      ),
      TransactionEntry(
        id: '3',
        dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 5, 11)),
        type: 'expense',
        paymentMode: 'Online',
        amount: 12500,
        category: 'Home Loan',
        note: 'EMI',
      ),
      TransactionEntry(
        id: '4',
        dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 12, 19)),
        type: 'expense',
        paymentMode: 'Cash',
        amount: 350,
        category: 'Food',
        note: 'Dinner outside',
        location: 'City Mall',
      ),
    ];

    test('computes salary, bonus, cash/online, categories, and net', () {
      final summary = MonthlySummary.fromEntries(jan2027);
      expect(summary.salaryIncome, 15000);
      expect(summary.bonusIncome, 5000);
      expect(summary.otherIncome, 0);
      expect(summary.totalIncome, 20000);
      expect(summary.totalExpense, 12850);
      expect(summary.cashIncome, 0);
      expect(summary.onlineIncome, 20000);
      expect(summary.cashSpent, 350);
      expect(summary.onlineSpent, 12500);
      expect(summary.cashBalance, -350);
      expect(summary.onlineBalance, 7500);
      expect(summary.net, 7150);
      expect(summary.expenseByCategory.keys.first, 'Home Loan');
      expect(summary.expenseByCategory['Food'], 350);
    });

    test('computes remaining Cash (In Hand) and Online balances for opening balances', () {
      final openingEntries = [
        TransactionEntry(
          id: 'open_cash',
          dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 1, 9)),
          type: 'income',
          incomeKind: 'Previous Balance',
          paymentMode: 'Cash',
          amount: 700,
          category: 'Previous Balance',
          note: 'Hand cash from Dec',
        ),
        TransactionEntry(
          id: 'open_online',
          dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 1, 9)),
          type: 'income',
          incomeKind: 'Previous Balance',
          paymentMode: 'Online',
          amount: 657,
          category: 'Previous Balance',
          note: 'Account balance from Dec',
        ),
        TransactionEntry(
          id: 'spend_cash',
          dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 1, 11)),
          type: 'expense',
          paymentMode: 'Cash',
          amount: 30,
          category: 'Food',
          note: 'Tea',
        ),
      ];

      final summary = MonthlySummary.fromEntries(openingEntries);
      expect(summary.totalIncome, 1357);
      expect(summary.otherIncome, 1357);
      expect(summary.cashIncome, 700);
      expect(summary.onlineIncome, 657);
      expect(summary.cashSpent, 30);
      expect(summary.onlineSpent, 0);
      expect(summary.cashBalance, 670);
      expect(summary.onlineBalance, 657);
      expect(summary.net, 1327);
      expect(summary.cashSpentRatio, closeTo(30 / 700, 0.0001));
      expect(summary.onlineSpentRatio, 0);
    });

    test('filters by type, payment mode, category, and search query', () {
      expect(
        filterTransactions(jan2027, typeFilter: MoneyTypeFilter.income).length,
        2,
      );
      expect(filterTransactions(jan2027, modeFilter: 'Cash').single.id, '4');
      expect(
        filterTransactions(jan2027, categoryFilter: 'Home Loan').single.id,
        '3',
      );
      expect(filterTransactions(jan2027, searchQuery: 'mall').single.id, '4');
    });
  });

  group('MoneyController CRUD with in-memory repo', () {
    test('supports add, update, month filtering, and delete', () async {
      final repo = _InMemoryTransactionRepo();
      final controller = MoneyController(repository: repo);

      final decEntry = TransactionEntry(
        id: 'dec_1',
        dateUtc: AppDateUtils.toUtcIso(DateTime(2026, 12, 22, 18)),
        type: 'expense',
        paymentMode: 'Cash',
        amount: 120,
        category: 'Food',
        note: 'Tea & snacks',
      );
      final janEntry = TransactionEntry(
        id: 'jan_1',
        dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 1, 9)),
        type: 'income',
        incomeKind: 'Salary',
        paymentMode: 'Online',
        amount: 15000,
        category: 'Salary',
      );

      await controller.addTransaction(decEntry);
      expect(controller.selectedMonthKey, '2026-12');
      expect(controller.summary.totalExpense, 120);

      await controller.addTransaction(janEntry);
      expect(controller.selectedMonthKey, '2027-01');
      expect(controller.summary.salaryIncome, 15000);
      expect(controller.entries.length, 1);

      await controller.updateTransaction(janEntry.copyWith(amount: 16000));
      expect(controller.summary.salaryIncome, 16000);

      await controller.deleteTransaction('jan_1');
      expect(controller.entries, isEmpty);
      expect(controller.summary.totalIncome, 0);
    });
  });
}
