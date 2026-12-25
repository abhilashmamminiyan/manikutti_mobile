import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:manikutti_flutter/core/models/bill_item.dart';
import 'package:manikutti_flutter/core/services/bill_header_service.dart';
import 'package:manikutti_flutter/core/services/bill_item_history_service.dart';
import 'package:manikutti_flutter/features/bill_maker/bill_maker_screen.dart';
import 'package:manikutti_flutter/features/bill_maker/widgets/manikutti_receipt_card.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    BillHeaderService.instance.setForTesting(const BillHeaderConfig());
    BillItemHistoryService.instance.resetForTesting();
  });

  group('BillDraft & BillUnits', () {
    test('sums item totalPrice directly without multiplying by quantity', () {
      final draft = BillDraft(
        billNumber: 'MK-20261225-1100',
        dateLocal: DateTime(2026, 12, 25, 11, 0),
        header: const BillHeaderConfig(),
        items: const [
          BillItem(
            id: '1',
            name: 'Tomato',
            quantity: 0.5,
            unit: 'kg',
            totalPrice: 30,
            category: BillCategory.vegetable,
          ),
          BillItem(
            id: '2',
            name: 'Coconut Oil',
            quantity: 1,
            unit: 'L',
            totalPrice: 240.5,
            category: BillCategory.grocery,
          ),
          BillItem(
            id: '3',
            name: 'Egg',
            quantity: 6,
            unit: 'pcs',
            totalPrice: 42,
            category: BillCategory.dairy,
          ),
        ],
      );

      expect(draft.itemCount, 3);
      expect(draft.grandTotal, closeTo(312.5, 0.001));
      expect(draft.totalsByCategory[BillCategory.vegetable], 30);
      expect(draft.totalsByCategory[BillCategory.grocery], 240.5);
      expect(draft.totalsByCategory[BillCategory.dairy], 42);
      expect(BillDraft.formatAmount(draft.grandTotal), '₹312.50');
      expect(BillDraft.formatAmount(120), '₹120');
    });

    test('formats quantities cleanly across units and kg fractions', () {
      expect(BillUnits.formatQuantity(2, 'pcs'), '2 pcs');
      expect(BillUnits.formatQuantity(0.25, 'kg'), '1/4 kg');
      expect(BillUnits.formatQuantity(0.5, 'kg'), '1/2 kg');
      expect(BillUnits.formatQuantity(0.75, 'kg'), '3/4 kg');
      expect(BillUnits.formatQuantity(1.5, 'kg'), '1 1/2 kg');
      expect(BillUnits.formatQuantity(1.25, 'L'), '1 1/4 L');
      expect(BillUnits.formatQuantity(500, 'g'), '500 g');
    });

    test('parses decimal, simple fraction, and mixed fraction quantities', () {
      expect(BillUnits.parseQuantity('1/4'), closeTo(0.25, 0.0001));
      expect(BillUnits.parseQuantity('1/2'), closeTo(0.5, 0.0001));
      expect(BillUnits.parseQuantity('3/4'), closeTo(0.75, 0.0001));
      expect(BillUnits.parseQuantity('1 1/2'), closeTo(1.5, 0.0001));
      expect(BillUnits.parseQuantity('0.75'), closeTo(0.75, 0.0001));
      expect(BillUnits.parseQuantity('1/0'), isNull);
    });

    test(
      'BillItemHistoryService saves Malayalam & English item names',
      () async {
        final history = BillItemHistoryService.instance;
        await history.load();
        await history.remember(BillCategory.vegetable, 'തക്കാളി');
        await history.remember(BillCategory.vegetable, 'Tomato');
        await history.remember(BillCategory.vegetable, 'തക്കാളി');

        final saved = history.savedFor(BillCategory.vegetable);
        expect(saved, ['തക്കാളി', 'Tomato']);

        final filtered = history.suggestionsFor(
          BillCategory.vegetable,
          query: 'തക്ക',
        );
        expect(filtered.saved, ['തക്കാളി']);

        await history.remove(BillCategory.vegetable, 'Tomato');
        expect(history.savedFor(BillCategory.vegetable), ['തക്കാളി']);

        // Reload from SharedPreferences to verify persistence.
        history.resetForTesting();
        await history.load();
        expect(history.savedFor(BillCategory.vegetable), ['തക്കാളി']);
      },
    );

    test('BillHeaderConfig round-trips JSON safely', () {
      const original = BillHeaderConfig(
        title: 'MANIKUTTI FRESH',
        subtitle: 'Daily Veg & Grocery',
        phone: '+91 99999 00000',
        address: 'Kozhikode, Kerala',
        footerNote: 'Visit again!',
      );
      final restored = BillHeaderConfig.fromJsonString(original.toJsonString());
      expect(restored.title, 'MANIKUTTI FRESH');
      expect(restored.subtitle, 'Daily Veg & Grocery');
      expect(restored.phone, '+91 99999 00000');
      expect(restored.address, 'Kozhikode, Kerala');
      expect(restored.footerNote, 'Visit again!');
    });

    test('BillHeaderConfig handles blank/corrupt input with defaults', () {
      final fallback = BillHeaderConfig.fromJsonString('{bad json');
      expect(fallback.displayTitle, BillHeaderConfig.defaultTitle);
      expect(fallback.displaySubtitle, BillHeaderConfig.defaultSubtitle);
      expect(fallback.displayFooter, BillHeaderConfig.defaultFooterNote);
    });
  });

  group('BillMakerScreen widget tests', () {
    testWidgets('adds grocery and vegetable items and computes grand total', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: BillMakerScreen()));
      await tester.pumpAndSettle();

      // Add Tomato (500 g, total ₹30)
      await tester.enterText(
        find.byKey(const Key('bill_item_name_field')),
        'Tomato',
      );
      await tester.enterText(
        find.byKey(const Key('bill_item_qty_field')),
        '500',
      );
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('g').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('bill_item_price_field')),
        '30',
      );
      await tester.tap(find.byKey(const Key('bill_add_item_button')));
      await tester.pumpAndSettle();

      // Add Rice (2 kg, total ₹110)
      await tester.enterText(
        find.byKey(const Key('bill_item_name_field')),
        'Rice',
      );
      await tester.enterText(find.byKey(const Key('bill_item_qty_field')), '2');
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('kg').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('bill_item_price_field')),
        '110',
      );
      await tester.tap(find.byKey(const Key('bill_add_item_button')));
      await tester.pumpAndSettle();

      expect(find.text('Tomato'), findsOneWidget);
      expect(find.text('Rice'), findsOneWidget);
      expect(find.text('₹140'), findsWidgets);

      final totalWidget = tester.widget<Text>(
        find.byKey(const Key('bill_grand_total_text')),
      );
      expect(totalWidget.data, '₹140');
    });

    testWidgets('ManikuttiReceiptCard renders header, items & total cleanly', (
      tester,
    ) async {
      final draft = BillDraft(
        billNumber: 'MK-20261225-1107',
        dateLocal: DateTime(2026, 12, 25, 11, 7),
        header: const BillHeaderConfig(
          title: 'MANIKUTTI STORE',
          subtitle: 'Fresh Groceries & Vegetables',
          phone: '9876543210',
          address: 'Main Road, Kerala',
          footerNote: 'Thank you for shopping!',
        ),
        customerNote: 'Delivered at home',
        items: const [
          BillItem(
            id: '1',
            name: 'Onion',
            quantity: 1.5,
            unit: 'kg',
            totalPrice: 60,
            category: BillCategory.vegetable,
          ),
          BillItem(
            id: '2',
            name: 'Milk',
            quantity: 1,
            unit: 'L',
            totalPrice: 56,
            category: BillCategory.dairy,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ManikuttiReceiptCard(draft: draft),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('MANIKUTTI STORE'), findsOneWidget);
      expect(find.text('Fresh Groceries & Vegetables'), findsOneWidget);
      expect(find.text('Ph: 9876543210'), findsOneWidget);
      expect(find.text('1. Onion'), findsOneWidget);
      expect(find.text('1 1/2 kg'), findsOneWidget);
      expect(find.text('2. Milk'), findsOneWidget);
      expect(find.text('1 L'), findsOneWidget);
      expect(find.text('₹116'), findsOneWidget);
      expect(find.text('Note: Delivered at home'), findsOneWidget);
      expect(find.text('Thank you for shopping!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('supports kg fraction quick chips and Malayalam item names', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: BillMakerScreen()));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('bill_item_name_field')),
        'സവാള',
      );
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('kg').last);
      await tester.pumpAndSettle();

      // Quick kg fraction chips appear
      expect(find.byKey(const Key('bill_quick_qty_1/4')), findsOneWidget);
      expect(find.byKey(const Key('bill_quick_qty_1/2')), findsOneWidget);
      expect(find.byKey(const Key('bill_quick_qty_3/4')), findsOneWidget);

      await tester.tap(find.byKey(const Key('bill_quick_qty_1/2')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('bill_item_price_field')),
        '40',
      );
      await tester.tap(find.byKey(const Key('bill_add_item_button')));
      await tester.pumpAndSettle();

      expect(find.text('സവാള'), findsWidgets);
      expect(find.text('1/2 kg • Veg'), findsOneWidget);
      expect(
        BillItemHistoryService.instance.savedFor(BillCategory.vegetable),
        contains('സവാള'),
      );
    });
  });
}
