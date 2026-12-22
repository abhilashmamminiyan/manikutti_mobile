import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/models/transaction_entry.dart';
import 'package:manikutti_flutter/features/money/money_controller.dart';
import 'package:manikutti_flutter/main.dart';

class _EmptyRepo implements TransactionRepository {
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

void main() {
  testWidgets('AppShell renders 4 tabs and Money Add flow works', (
    tester,
  ) async {
    final repo = _EmptyRepo();
    MoneyController.instance.useRepositoryForTesting(repo);
    await MoneyController.instance.loadMonth(DateTime(2027, 1));

    await tester.pumpWidget(const ManikuttiApp());

    // Home tab shows 2027 defaults
    expect(find.text('2027 Personal Tracker'), findsOneWidget);
    expect(find.text('₹15,000'), findsOneWidget);
    expect(find.text('₹13,868'), findsOneWidget);
    expect(find.text('₹1,132'), findsOneWidget);

    // Switch to Money tab and add a Cash expense
    await tester.tap(find.text('Money'));
    await tester.pumpAndSettle();
    expect(find.text('No entries logged for this month yet'), findsOneWidget);

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, '250');
    await tester.tap(find.text('Cash (Hand)'));
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    expect(find.text('-₹250'), findsNWidgets(2));
    expect(find.text('Cash ₹250'), findsOneWidget);
    expect(find.text('Cash'), findsWidgets);

    // Switch to Fixed tab and confirm all 5 fixed bills render
    await tester.tap(find.text('Fixed'));
    await tester.pumpAndSettle();
    expect(find.text('Home Loan'), findsOneWidget);
    expect(find.text('Home Wi-Fi'), findsOneWidget);
    expect(find.text('My Mobile Recharge'), findsOneWidget);
    expect(find.text('Her Mobile Recharge'), findsOneWidget);
    expect(find.text('Petrol (Visit Travel)'), findsOneWidget);

    // Switch to Diary tab
    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();
    expect(find.text('2027 Daily Diary'), findsOneWidget);
  });
}
