import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/constants/v1_defaults.dart';
import 'package:manikutti_flutter/core/models/daily_log_entry.dart';
import 'package:manikutti_flutter/core/models/fixed_bill.dart';
import 'package:manikutti_flutter/core/models/transaction_entry.dart';
import 'package:manikutti_flutter/core/utils/date_utils.dart';
import 'package:manikutti_flutter/features/daily_log/daily_log_controller.dart';
import 'package:manikutti_flutter/features/fixed_bills/fixed_bills_controller.dart';
import 'package:manikutti_flutter/features/money/money_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryMoneyRepo implements TransactionRepository {
  final List<TransactionEntry> items = [];

  @override
  Future<List<TransactionEntry>> getForMonth(String monthKey) async =>
      items.where((e) => e.monthKey == monthKey).toList();

  @override
  Future<void> insert(TransactionEntry entry) async => items.add(entry);

  @override
  Future<void> update(TransactionEntry entry) async {
    final idx = items.indexWhere((e) => e.id == entry.id);
    if (idx >= 0) items[idx] = entry;
  }

  @override
  Future<void> delete(String id) async => items.removeWhere((e) => e.id == id);
}

class _InMemoryBillsRepo implements FixedBillRepository {
  _InMemoryBillsRepo(this.items);
  final List<FixedBill> items;

  @override
  Future<List<FixedBill>> getAll() async => List.of(items);

  @override
  Future<void> upsert(FixedBill bill) async {
    items.removeWhere((b) => b.id == bill.id);
    items.add(bill);
  }

  @override
  Future<void> delete(String id) async => items.removeWhere((b) => b.id == id);
}

class _InMemoryDiaryRepo implements DailyLogRepository {
  final List<DailyLogEntry> items = [];

  @override
  Future<List<DailyLogEntry>> getForMonth(String monthKey) async => items
      .where((e) => AppDateUtils.monthKeyFromUtc(e.dateUtc) == monthKey)
      .toList();

  @override
  Future<void> insert(DailyLogEntry entry) async => items.add(entry);

  @override
  Future<void> update(DailyLogEntry entry) async {
    final idx = items.indexWhere((e) => e.id == entry.id);
    if (idx >= 0) items[idx] = entry;
  }

  @override
  Future<void> delete(String id) async => items.removeWhere((e) => e.id == id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('FixedBillsProgress & controller', () {
    test('tracks paid count, amount, and remaining out of ₹13,868', () async {
      final moneyRepo = _InMemoryMoneyRepo();
      MoneyController.instance.useRepositoryForTesting(moneyRepo);
      await MoneyController.instance.loadMonth(DateTime(2027, 1));

      final seededBills = V1Defaults.fixedBills
          .map(
            (s) => FixedBill(
              id: s.id,
              title: s.title,
              defaultAmount: s.amount,
              category: s.category,
              dueDay: s.dueDay,
            ),
          )
          .toList();

      final billsController = FixedBillsController.instance;
      billsController.useRepositoryForTesting(_InMemoryBillsRepo(seededBills));
      await billsController.loadBills();

      var progress = FixedBillsProgress.compute(
        billsController.activeBills,
        MoneyController.instance.entries,
      );
      expect(progress.totalCount, 5);
      expect(progress.paidCount, 0);
      expect(progress.totalExpected, 13868);
      expect(progress.remaining, 13868);

      // Mark Home Loan paid via Online
      final homeLoan = billsController.activeBills.firstWhere(
        (b) => b.id == 'fixed_home_loan',
      );
      await billsController.markBillPaid(
        bill: homeLoan,
        paymentMode: 'Online',
        amount: 12500,
        date: DateTime(2027, 1, 5),
      );

      progress = FixedBillsProgress.compute(
        billsController.activeBills,
        MoneyController.instance.entries,
      );
      expect(progress.paidCount, 1);
      expect(progress.totalPaid, 12500);
      expect(progress.remaining, 1368);
      expect(progress.isPaid('fixed_home_loan'), isTrue);

      // Undo payment
      final linkedTx = progress.paidTransactionByBillId['fixed_home_loan']!;
      await billsController.unmarkBillPaid(linkedTx);
      progress = FixedBillsProgress.compute(
        billsController.activeBills,
        MoneyController.instance.entries,
      );
      expect(progress.paidCount, 0);
      expect(MoneyController.instance.entries, isEmpty);
    });
  });

  group('DailyLogController & filtering', () {
    test(
      'tracks logged days, unique locations, and filters accurately',
      () async {
        final repo = _InMemoryDiaryRepo();
        final controller = DailyLogController(repository: repo);
        await controller.loadMonth(DateTime(2027, 1));

        await controller.addLog(
          DailyLogEntry(
            id: 'l1',
            dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 1, 9)),
            activityTitle: 'New Year morning ride',
            eventType: 'Travel',
            location: 'Kozhikode Beach',
          ),
        );
        await controller.addLog(
          DailyLogEntry(
            id: 'l2',
            dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 12, 11)),
            activityTitle: 'Visited GF',
            eventType: 'Visit',
            location: 'Kochi',
            note: 'Monthly trip',
          ),
        );

        expect(controller.entries.length, 2);
        expect(controller.loggedDays, {1, 12});
        expect(controller.uniqueLocations, {'Kozhikode Beach', 'Kochi'});

        controller.selectDay(12);
        expect(controller.filteredEntries.single.id, 'l2');

        controller.selectDay(12); // toggle off
        expect(controller.filteredEntries.length, 2);

        controller.setEventTypeFilter('Travel');
        expect(controller.filteredEntries.single.id, 'l1');

        controller.clearFilters();
        controller.setSearchQuery('monthly');
        expect(controller.filteredEntries.single.id, 'l2');
      },
    );
  });
}
