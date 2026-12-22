import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/main.dart';

void main() {
  testWidgets('AppShell renders all 4 tabs and switches views', (tester) async {
    await tester.pumpWidget(const ManikuttiApp());

    // Home tab shows 2027 defaults
    expect(find.text('2027 Personal Tracker'), findsOneWidget);
    expect(find.text('₹15,000'), findsOneWidget);
    expect(find.text('₹13,868'), findsOneWidget);
    expect(find.text('₹1,132'), findsOneWidget);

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
