import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/services/custom_options_service.dart';
import 'package:manikutti_flutter/core/widgets/type_selector_chips.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CustomOptionsService.instance.resetForTesting();
  });

  group('CustomOptionsService', () {
    test('adds, deduplicates, persists, and removes custom options', () async {
      final service = CustomOptionsService.instance;
      await service.init();

      final added = await service.addCustom(
        OptionGroup.expenseCategory,
        '  Coffee  ',
      );
      expect(added, 'Coffee');
      expect(service.isCustom(OptionGroup.expenseCategory, 'Coffee'), isTrue);

      final options = service.optionsFor(OptionGroup.expenseCategory);
      expect(options.contains('Coffee'), isTrue);
      expect(options.last, 'Other');

      // Case-insensitive duplicate reuses existing spelling
      final dup = await service.addCustom(
        OptionGroup.expenseCategory,
        'coffee',
      );
      expect(dup, 'Coffee');
      expect(service.customFor(OptionGroup.expenseCategory).length, 1);

      // Persists across reload
      service.resetForTesting();
      await service.init();
      expect(service.isCustom(OptionGroup.expenseCategory, 'Coffee'), isTrue);

      // Removes cleanly
      await service.removeCustom(OptionGroup.expenseCategory, 'Coffee');
      expect(service.isCustom(OptionGroup.expenseCategory, 'Coffee'), isFalse);
      expect(
        service.optionsFor(OptionGroup.expenseCategory).contains('Coffee'),
        isFalse,
      );
    });
  });

  group('TypeSelectorChips', () {
    testWidgets('shows text field for Other and delete x for custom chips', (
      tester,
    ) async {
      final service = CustomOptionsService.instance;
      await service.init();
      await service.addCustom(OptionGroup.eventType, 'Study');

      var selected = 'Personal';
      final customController = TextEditingController();
      addTearDown(customController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return TypeSelectorChips(
                  group: OptionGroup.eventType,
                  selectedValue: selected,
                  onChanged: (value) => setState(() => selected = value),
                  customController: customController,
                  customLabel: 'Custom event type',
                  customHint: 'e.g. Study',
                );
              },
            ),
          ),
        ),
      );

      // Text field hidden until "Other" is tapped
      expect(find.text('Custom event type'), findsNothing);
      expect(find.text('Study'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);

      // Tapping Other reveals the custom text field
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();
      expect(find.text('Custom event type'), findsOneWidget);

      // Tapping delete x removes custom chip "Study"
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('Study'), findsNothing);
    });
  });
}
