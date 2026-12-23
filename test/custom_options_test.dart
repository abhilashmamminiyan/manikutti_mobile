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

      final dup = await service.addCustom(
        OptionGroup.expenseCategory,
        'coffee',
      );
      expect(dup, 'Coffee');
      expect(service.customFor(OptionGroup.expenseCategory).length, 1);

      service.resetForTesting();
      await service.init();
      expect(service.isCustom(OptionGroup.expenseCategory, 'Coffee'), isTrue);

      await service.removeOption(OptionGroup.expenseCategory, 'Coffee');
      expect(service.isCustom(OptionGroup.expenseCategory, 'Coffee'), isFalse);
    });

    test('hides built-in defaults, persists, and restores cleanly', () async {
      final service = CustomOptionsService.instance;
      await service.init();

      await service.removeOption(OptionGroup.eventType, 'Outing');
      expect(
        service.optionsFor(OptionGroup.eventType).contains('Outing'),
        isFalse,
      );
      expect(service.totalHiddenCount, 1);

      // 'Other' can never be hidden
      await service.removeOption(OptionGroup.eventType, 'Other');
      expect(
        service.optionsFor(OptionGroup.eventType).contains('Other'),
        isTrue,
      );

      // Persists across reload
      service.resetForTesting();
      await service.init();
      expect(service.totalHiddenCount, 1);
      expect(
        service.optionsFor(OptionGroup.eventType).contains('Outing'),
        isFalse,
      );

      await service.restoreHiddenDefaults();
      expect(service.totalHiddenCount, 0);
      expect(
        service.optionsFor(OptionGroup.eventType).contains('Outing'),
        isTrue,
      );
    });
  });

  group('TypeSelectorChips', () {
    testWidgets('shows x on every chip except Other and text field for Other', (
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

      // Every option except 'Other' displays an 'x' delete/hide icon
      final totalOptions = service.optionsFor(OptionGroup.eventType).length;
      expect(find.byIcon(Icons.close), findsNWidgets(totalOptions - 1));

      // Text field hidden until "Other" is tapped
      expect(find.text('Custom event type'), findsNothing);
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();
      expect(find.text('Custom event type'), findsOneWidget);

      // Removing a default chip hides it cleanly
      await service.removeOption(OptionGroup.eventType, 'Work');
      await tester.pumpAndSettle();
      expect(find.text('Work'), findsNothing);
    });
  });
}
