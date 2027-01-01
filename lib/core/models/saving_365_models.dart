import 'dart:math' as math;

/// A single ticked amount (₹1..₹365) for the Saving 365 challenge.
class Saving365Tick {
  const Saving365Tick({
    required this.year,
    required this.amount,
    required this.savedDateUtc,
    this.note = '',
    this.synced = false,
  });

  final int year;
  final int amount;
  final String savedDateUtc;
  final String note;
  final bool synced;

  /// Deterministic cross-device ID matching the Google Sheets `ID` column.
  String get id => '$year-$amount';

  Saving365Tick copyWith({
    int? year,
    int? amount,
    String? savedDateUtc,
    String? note,
    bool? synced,
  }) {
    return Saving365Tick(
      year: year ?? this.year,
      amount: amount ?? this.amount,
      savedDateUtc: savedDateUtc ?? this.savedDateUtc,
      note: note ?? this.note,
      synced: synced ?? this.synced,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'year': year,
    'amount': amount,
    'savedDateUtc': savedDateUtc,
    'note': note,
    'synced': synced,
  };

  Map<String, dynamic> toApiPayload() => {
    'id': id,
    'year': year,
    'amount': amount,
    'savedDateUtc': savedDateUtc,
    'note': note,
  };

  static Saving365Tick? fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    final amount = (json['amount'] as num?)?.toInt() ?? 0;
    if (amount < 1 || amount > 365) return null;
    final year =
        (json['year'] as num?)?.toInt() ?? Saving365Constants.defaultYear;
    final savedDateUtc = json['savedDateUtc']?.toString() ?? '';
    return Saving365Tick(
      year: year,
      amount: amount,
      savedDateUtc: savedDateUtc,
      note: json['note']?.toString() ?? '',
      synced: syncedOverride ?? (json['synced'] == true),
    );
  }
}

class Saving365Constants {
  const Saving365Constants._();

  static const int defaultYear = 2027;
  static const int totalDays = 365;
  static const int totalTarget = (totalDays * (totalDays + 1)) ~/ 2; // 66,795
  static const double balancedMonthlyTarget = totalTarget / 12.0; // 5,566.25
  static const int highTierThreshold = 300;
  static const int highTierTotalCount = totalDays - highTierThreshold + 1; // 66
  static const int highTierTotalAmount =
      ((highTierThreshold + totalDays) * highTierTotalCount) ~/ 2; // 21,945
  static const int defaultSalaryDay = 1;
  static const int salaryWindowLength = 7;
}

enum Saving365Filter { all, remaining, saved, highTier }

enum Saving365Sort { ascending, descending }

/// Aggregated stats computed from the current set of ticks.
class Saving365Summary {
  const Saving365Summary({
    required this.year,
    required this.savedCount,
    required this.savedAmount,
    required this.remainingCount,
    required this.remainingAmount,
    required this.highTierRemainingCount,
    required this.highTierRemainingAmount,
    required this.calendarDaysLeft,
    required this.monthlyTotals,
  });

  final int year;
  final int savedCount;
  final int savedAmount;
  final int remainingCount;
  final int remainingAmount;
  final int highTierRemainingCount;
  final int highTierRemainingAmount;
  final int calendarDaysLeft;

  /// 12-element list (index 0 = Jan, index 11 = Dec).
  final List<int> monthlyTotals;

  double get progressRatio => savedAmount / Saving365Constants.totalTarget;

  double get daysProgressRatio => savedCount / Saving365Constants.totalDays;

  double get avgNeededPerRemainingDay =>
      remainingCount == 0 ? 0 : remainingAmount / remainingCount;

  bool get isCompleted => remainingCount == 0;

  bool get allHighTierCleared => highTierRemainingCount == 0;

  factory Saving365Summary.compute(
    Map<int, Saving365Tick> ticks, {
    int year = Saving365Constants.defaultYear,
    DateTime? now,
  }) {
    final today = (now ?? DateTime.now()).toLocal();
    var savedCount = 0;
    var savedAmount = 0;
    var highSavedCount = 0;
    var highSavedAmount = 0;
    final monthlyTotals = List<int>.filled(12, 0);

    for (final tick in ticks.values) {
      if (tick.year != year) continue;
      if (tick.amount < 1 || tick.amount > Saving365Constants.totalDays)
        continue;
      savedCount++;
      savedAmount += tick.amount;
      if (tick.amount >= Saving365Constants.highTierThreshold) {
        highSavedCount++;
        highSavedAmount += tick.amount;
      }
      final parsed = DateTime.tryParse(tick.savedDateUtc)?.toLocal();
      if (parsed != null && parsed.year == year) {
        monthlyTotals[parsed.month - 1] += tick.amount;
      }
    }

    final endOfYear = DateTime(year, 12, 31);
    final todayDate = DateTime(today.year, today.month, today.day);
    final int calendarDaysLeft;
    if (todayDate.isAfter(endOfYear)) {
      calendarDaysLeft = 0;
    } else if (todayDate.year < year) {
      calendarDaysLeft = Saving365Constants.totalDays;
    } else {
      calendarDaysLeft = endOfYear.difference(todayDate).inDays + 1;
    }

    return Saving365Summary(
      year: year,
      savedCount: savedCount,
      savedAmount: savedAmount,
      remainingCount: Saving365Constants.totalDays - savedCount,
      remainingAmount: Saving365Constants.totalTarget - savedAmount,
      highTierRemainingCount:
          Saving365Constants.highTierTotalCount - highSavedCount,
      highTierRemainingAmount:
          Saving365Constants.highTierTotalAmount - highSavedAmount,
      calendarDaysLeft: calendarDaysLeft,
      monthlyTotals: monthlyTotals,
    );
  }
}

enum SuggestionTone { salaryBoost, balanced, gentle, complete }

/// Actionable daily recommendation driven by available balance, days left,
/// and whether the user is in their start-of-month salary window.
class Saving365Suggestion {
  const Saving365Suggestion({
    required this.tone,
    required this.headline,
    required this.reason,
    required this.suggestedAmount,
    required this.salaryDayPicks,
    required this.isInSalaryWindow,
    required this.dailyPaceNeeded,
    required this.availableBalance,
  });

  final SuggestionTone tone;
  final String headline;
  final String reason;
  final int? suggestedAmount;
  final List<int> salaryDayPicks;
  final bool isInSalaryWindow;
  final double dailyPaceNeeded;
  final double availableBalance;

  static bool isWithinSalaryWindow(DateTime date, int salaryDay) {
    final normalizedStart = salaryDay.clamp(1, 28);
    final daysInMonth = DateTime(date.year, date.month + 1, 0).day;
    final day = date.day;
    final delta = (day - normalizedStart + daysInMonth) % daysInMonth;
    return delta >= 0 && delta < Saving365Constants.salaryWindowLength;
  }

  /// Generates a practical recommendation for today.
  ///
  /// - In the **salary window** (default days 1–7) with comfortable balance,
  ///   pushes the highest unticked amounts (`₹365`, `₹364`, ...) to eliminate
  ///   December stress early.
  /// - When balance is **tight**, suggests a smaller unticked amount so the
  ///   streak continues without stress.
  /// - Otherwise picks the **best unticked amount** that fits both the
  ///   remaining daily pace and a safe slice of [availableBalance].
  factory Saving365Suggestion.compute({
    required Map<int, Saving365Tick> ticks,
    required double availableBalance,
    int year = Saving365Constants.defaultYear,
    int salaryDay = Saving365Constants.defaultSalaryDay,
    DateTime? now,
  }) {
    final today = (now ?? DateTime.now()).toLocal();
    final remaining = <int>[];
    for (var amt = 1; amt <= Saving365Constants.totalDays; amt++) {
      if (!ticks.containsKey(amt)) remaining.add(amt);
    }

    final summary = Saving365Summary.compute(ticks, year: year, now: today);
    final effectiveDaysLeft = math.max(1, summary.remainingCount);
    final dailyPace = remaining.isEmpty
        ? 0.0
        : summary.remainingAmount / effectiveDaysLeft;
    final inSalaryWindow = isWithinSalaryWindow(today, salaryDay);

    if (remaining.isEmpty) {
      return Saving365Suggestion(
        tone: SuggestionTone.complete,
        headline: 'Challenge Complete!',
        reason: 'You saved all ₹66,795 across 365 days!',
        suggestedAmount: null,
        salaryDayPicks: const [],
        isInSalaryWindow: inSalaryWindow,
        dailyPaceNeeded: 0,
        availableBalance: availableBalance,
      );
    }

    final highest = remaining.last;
    final smallest = remaining.first;
    final salaryPicks = remaining.reversed.take(3).toList();

    // Case 1: Tight / negative balance -> keep streak easy.
    if (availableBalance <= 0) {
      return Saving365Suggestion(
        tone: SuggestionTone.gentle,
        headline: 'Save ₹$smallest today (Light Day)',
        reason:
            'Your available balance is tight right now. Ticking a small box keeps your streak alive stress-free.',
        suggestedAmount: smallest,
        salaryDayPicks: salaryPicks,
        isInSalaryWindow: inSalaryWindow,
        dailyPaceNeeded: dailyPace,
        availableBalance: availableBalance,
      );
    }

    // Case 2: Salary-day window with enough balance to knock out the highest box.
    if (inSalaryWindow && availableBalance >= highest) {
      final hasHighTierLeft = highest >= Saving365Constants.highTierThreshold;
      return Saving365Suggestion(
        tone: SuggestionTone.salaryBoost,
        headline: 'Salary Tip: Save ₹$highest today',
        reason: hasHighTierLeft
            ? 'Clear ₹300+ boxes early right after salary so December stays stress-free. ${summary.highTierRemainingCount} high boxes left.'
            : 'All ₹300+ boxes are cleared! Knock out ₹$highest while balance is fresh.',
        suggestedAmount: highest,
        salaryDayPicks: salaryPicks,
        isInSalaryWindow: true,
        dailyPaceNeeded: dailyPace,
        availableBalance: availableBalance,
      );
    }

    // Case 3: Safe daily budget based on available balance vs. remaining calendar days.
    final safeSlice = math.max(
      availableBalance / math.max(1, math.min(summary.calendarDaysLeft, 30)),
      dailyPace,
    );
    final budgetCap = math.min(availableBalance, safeSlice);

    // Prefer the highest unticked box within budgetCap.
    int? chosen;
    for (final amt in remaining.reversed) {
      if (amt <= budgetCap) {
        chosen = amt;
        break;
      }
    }
    chosen ??= smallest;

    final tone = chosen >= Saving365Constants.highTierThreshold
        ? SuggestionTone.salaryBoost
        : (chosen <= 50 ? SuggestionTone.gentle : SuggestionTone.balanced);

    final reason = chosen >= Saving365Constants.highTierThreshold
        ? 'Your balance comfortably covers a ₹300+ box today — clearing big days now reduces December pressure.'
        : 'Based on ${summary.remainingCount} days left (avg ₹${dailyPace.round()}/day) and your available balance.';

    return Saving365Suggestion(
      tone: tone,
      headline: 'Suggested today: ₹$chosen',
      reason: reason,
      suggestedAmount: chosen,
      salaryDayPicks: salaryPicks,
      isInSalaryWindow: inSalaryWindow,
      dailyPaceNeeded: dailyPace,
      availableBalance: availableBalance,
    );
  }
}
