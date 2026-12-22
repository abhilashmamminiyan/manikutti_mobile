import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/constants/v1_defaults.dart';
import 'package:manikutti_flutter/core/models/daily_log_entry.dart';
import 'package:manikutti_flutter/core/models/fixed_bill.dart';
import 'package:manikutti_flutter/core/models/transaction_entry.dart';
import 'package:manikutti_flutter/core/utils/date_utils.dart';
import 'package:manikutti_flutter/features/daily_log/daily_log_controller.dart';
import 'package:manikutti_flutter/features/fixed_bills/fixed_bills_controller.dart';
import 'package:manikutti_flutter/features/money/money_controller.dart';
import 'package:manikutti_flutter/main.dart';

class _EmptyMoneyRepo implements TransactionRepository {
  final List<TransactionEntry> items = [];

  @override
  Future<List<TransactionEntry>> getForMonth(String monthKey) async =>
      items.where((e) => e.monthKey == monthKey).toList();

  @override
  Future<void> insert(TransactionEntry entry) async => items.add(entry);

  @override
  Future<void> update(TransactionEntry entry) async {}

  @override
  Future<void> delete(String id) async => items.removeWhere((e) => e.id == id);
}

class _SeededBillsRepo implements FixedBillRepository {
  final List<FixedBill> items = V1Defaults.fixedBills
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

class _EmptyDiaryRepo implements DailyLogRepository {
  final List<DailyLogEntry> items = [];

  @override
  Future<List<DailyLogEntry>> getForMonth(String monthKey) async => items
      .where((e) => AppDateUtils.monthKeyFromUtc(e.dateUtc) == monthKey)
      .toList();

  @override
  Future<void> insert(DailyLogEntry entry) async => items.add(entry);

  @override
  Future<void> update(DailyLogEntry entry) async {}

  @override
  Future<void> delete(String id) async => items.removeWhere((e) => e.id == id);
}

void main() {
  testWidgets(
    'AppShell shows live dashboard diagrams and supports all core flows',
    (tester) async {
      MoneyController.instance.useRepositoryForTesting(_EmptyMoneyRepo());
      FixedBillsController.instance.useRepositoryForTesting(_SeededBillsRepo());
      DailyLogController.instance.useRepositoryForTesting(_EmptyDiaryRepo());

      await Future.wait([
        MoneyController.instance.loadMonth(DateTime(2027, 1)),
        FixedBillsController.instance.loadBills(),
        DailyLogController.instance.loadMonth(DateTime(2027, 1)),
      ]);

      await tester.pumpWidget(const ManikuttiApp());

      // Home tab renders live dashboard cards & quick actions
      expect(find.text('Monthly Income vs. Expense'), findsOneWidget);
      expect(find.text('Cash vs. Online Spending'), findsOneWidget);
      expect(find.text('Spending by Category'), findsOneWidget);
      expect(find.text('+ Expense'), findsOneWidget);
      expect(find.text('+ Income'), findsOneWidget);
      expect(find.text('+ Activity'), findsOneWidget);

      // Quick action: add a ₹250 Cash expense right from Home
      await tester.tap(find.text('+ Expense'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '250');
      await tester.tap(find.text('Cash (Hand)'));
      await tester.tap(find.text('Save Expense'));
      await tester.pumpAndSettle();

      // Dashboard Cash/Online bar & Donut chart update immediately
      expect(find.text('Cash (100%)'), findsOneWidget);
      await tester.drag(
        find.text('Cash vs. Online Spending'),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(find.text('Total Spent'), findsOneWidget);

      // Fixed tab: confirm 5 bills & 1-tap Pay on Home Loan
      await tester.tap(find.text('Fixed'));
      await tester.pumpAndSettle();
      expect(find.text('0 of 5 paid'), findsOneWidget);
      await tester.tap(find.text('Pay').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm Paid'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 5 paid'), findsOneWidget);

      // Diary tab: log an activity with location
      await tester.tap(find.text('Diary'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'Office first day',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Location Visited'),
        'Infopark',
      );
      await tester.tap(find.text('Save Activity'));
      await tester.pumpAndSettle();
      expect(find.text('1 logs • 1 places'), findsOneWidget);
    },
  );
}
