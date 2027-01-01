import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/models/saving_365_models.dart';
import 'package:manikutti_flutter/core/services/saving_365_service.dart';
import 'package:manikutti_flutter/core/theme/app_theme.dart';
import 'package:manikutti_flutter/features/saving_365/saving_365_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Saving365Service.instance.resetForTesting();
    await Saving365Service.instance.init();
  });

  group('Saving365 math & summary', () {
    test('constants match exact 1..365 arithmetic', () {
      expect(Saving365Constants.totalDays, 365);
      expect(Saving365Constants.totalTarget, 66795);
      expect(Saving365Constants.highTierTotalCount, 66);
      expect(Saving365Constants.highTierTotalAmount, 21945);
    });

    test('computes saved, remaining, high tier, and monthly breakdown', () {
      final ticks = {
        1: const Saving365Tick(
          year: 2027,
          amount: 1,
          savedDateUtc: '2027-01-02T05:00:00.000Z',
        ),
        365: const Saving365Tick(
          year: 2027,
          amount: 365,
          savedDateUtc: '2027-01-01T07:00:00.000Z',
        ),
      };

      final summary = Saving365Summary.compute(
        ticks,
        year: 2027,
        now: DateTime(2027, 1, 1),
      );

      expect(summary.savedCount, 2);
      expect(summary.savedAmount, 366);
      expect(summary.remainingCount, 363);
      expect(summary.remainingAmount, 66429);
      expect(summary.highTierRemainingCount, 65);
      expect(summary.highTierRemainingAmount, 21580);
      expect(summary.calendarDaysLeft, 365);
      expect(summary.monthlyTotals[0], 366);
    });
  });

  group('Saving365Suggestion algorithm', () {
    test('suggests highest box in salary window with healthy balance', () {
      final suggestion = Saving365Suggestion.compute(
        ticks: const {},
        availableBalance: 15000,
        salaryDay: 1,
        now: DateTime(2027, 1, 2),
      );

      expect(suggestion.isInSalaryWindow, isTrue);
      expect(suggestion.tone, SuggestionTone.salaryBoost);
      expect(suggestion.suggestedAmount, 365);
      expect(suggestion.salaryDayPicks, [365, 364, 363]);
    });

    test('suggests smallest box when balance is tight', () {
      final ticks = {
        1: const Saving365Tick(
          year: 2027,
          amount: 1,
          savedDateUtc: '2027-01-01T07:00:00.000Z',
        ),
      };
      final suggestion = Saving365Suggestion.compute(
        ticks: ticks,
        availableBalance: 0,
        salaryDay: 1,
        now: DateTime(2027, 1, 20),
      );

      expect(suggestion.tone, SuggestionTone.gentle);
      expect(suggestion.suggestedAmount, 2);
    });

    test('respects custom salary day window', () {
      expect(
        Saving365Suggestion.isWithinSalaryWindow(DateTime(2027, 1, 28), 28),
        isTrue,
      );
      expect(
        Saving365Suggestion.isWithinSalaryWindow(DateTime(2027, 2, 2), 28),
        isTrue,
      );
      expect(
        Saving365Suggestion.isWithinSalaryWindow(DateTime(2027, 2, 10), 28),
        isFalse,
      );
    });
  });

  group('Saving365Service persistence & UTC', () {
    test('ticking stores UTC ISO string and persists across init', () async {
      final localTime = DateTime(2027, 1, 1, 12, 30);
      await Saving365Service.instance.tickAmount(
        365,
        savedAt: localTime,
        syncRemote: false,
      );

      final saved = Saving365Service.instance.getTick(365);
      expect(saved, isNotNull);
      expect(saved!.savedDateUtc.endsWith('Z'), isTrue);
      expect(saved.synced, isFalse);

      await Saving365Service.instance.init();
      expect(Saving365Service.instance.isTicked(365), isTrue);
    });

    test('mergeRemoteTicks respects unsynced local and pending deletes', () async {
      await Saving365Service.instance.tickAmount(
        10,
        note: 'local edit',
        syncRemote: false,
      );
      await Saving365Service.instance.mergeRemoteTicks(
        const [
          Saving365Tick(
            year: 2027,
            amount: 10,
            savedDateUtc: '2027-01-01T00:00:00.000Z',
            note: 'remote old',
          ),
          Saving365Tick(
            year: 2027,
            amount: 20,
            savedDateUtc: '2027-01-01T00:00:00.000Z',
          ),
          Saving365Tick(
            year: 2027,
            amount: 30,
            savedDateUtc: '2027-01-01T00:00:00.000Z',
          ),
        ],
        pendingDeleteIds: const {'2027-30'},
      );

      expect(Saving365Service.instance.getTick(10)?.note, 'local edit');
      expect(Saving365Service.instance.isTicked(20), isTrue);
      expect(Saving365Service.instance.getTick(20)?.synced, isTrue);
      expect(Saving365Service.instance.isTicked(30), isFalse);
    });
  });

  testWidgets('Saving365Screen renders 1-365 chart and ticks with undo', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Saving365Screen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Saving 365'), findsOneWidget);
    expect(find.byKey(const Key('saving_365_tick_suggested_btn')), findsOneWidget);

    final tile1 = find.byKey(const Key('saving_365_tile_1'));
    await tester.scrollUntilVisible(
      tile1,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(tile1);
    await tester.pumpAndSettle();

    expect(Saving365Service.instance.isTicked(1), isTrue);
    expect(find.text('Saved ₹1! Great job!'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(Saving365Service.instance.isTicked(1), isFalse);
  });
}
