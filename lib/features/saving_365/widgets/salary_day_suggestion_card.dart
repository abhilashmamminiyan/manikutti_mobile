import 'package:flutter/material.dart';

import '../../../core/models/saving_365_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';

/// Top recommendation card that suggests what to save today based on
/// available balance, days left, and the user's editable salary-day window.
class SalaryDaySuggestionCard extends StatelessWidget {
  const SalaryDaySuggestionCard({
    super.key,
    required this.suggestion,
    required this.salaryDay,
    required this.isBalanceOverridden,
    required this.onTickSuggested,
    required this.onTickAmount,
    required this.onHighlightSuggested,
    required this.onEditBalance,
    required this.onEditSalaryDay,
  });

  final Saving365Suggestion suggestion;
  final int salaryDay;
  final bool isBalanceOverridden;
  final ValueChanged<int> onTickSuggested;
  final ValueChanged<int> onTickAmount;
  final ValueChanged<int> onHighlightSuggested;
  final VoidCallback onEditBalance;
  final VoidCallback onEditSalaryDay;

  Color _accentColor() {
    switch (suggestion.tone) {
      case SuggestionTone.salaryBoost:
        return const Color(0xFFD97706);
      case SuggestionTone.balanced:
        return AppTheme.brandTeal;
      case SuggestionTone.gentle:
        return const Color(0xFF0284C7);
      case SuggestionTone.complete:
        return AppTheme.incomeGreen;
    }
  }

  IconData _accentIcon() {
    switch (suggestion.tone) {
      case SuggestionTone.salaryBoost:
        return Icons.rocket_launch_outlined;
      case SuggestionTone.balanced:
        return Icons.lightbulb_outline;
      case SuggestionTone.gentle:
        return Icons.spa_outlined;
      case SuggestionTone.complete:
        return Icons.emoji_events_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentColor();
    final textTheme = Theme.of(context).textTheme;
    final suggested = suggestion.suggestedAmount;
    final windowEnd = (salaryDay + Saving365Constants.salaryWindowLength - 1)
        .clamp(1, 31);

    return Card(
      color: accent.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: accent.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: accent.withValues(alpha: 0.16),
                  child: Icon(_accentIcon(), color: accent, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        suggestion.headline,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        suggestion.isInSalaryWindow
                            ? 'Salary window active (day $salaryDay–$windowEnd)'
                            : 'Smart daily pick • Salary window: day $salaryDay–$windowEnd',
                        style: textTheme.bodySmall?.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Change salary day',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.calendar_month_outlined,
                    size: 19,
                    color: accent,
                  ),
                  onPressed: onEditSalaryDay,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              suggestion.reason,
              style: textTheme.bodySmall?.copyWith(height: 1.35),
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onEditBalance,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.surface.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.18)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.account_balance_wallet_outlined, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Available balance: ${AppDateUtils.formatRupees(suggestion.availableBalance)} (${isBalanceOverridden ? 'Custom' : 'From Money'})',
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      'Edit',
                      style: TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (suggested != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('saving_365_tick_suggested_btn'),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onPressed: () => onTickSuggested(suggested),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: Text(
                        'Tick ₹$suggested',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accent,
                      side: BorderSide(color: accent.withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 12,
                      ),
                    ),
                    onPressed: () => onHighlightSuggested(suggested),
                    icon: const Icon(Icons.my_location, size: 17),
                    label: const Text('Find'),
                  ),
                ],
              ),
            ],
            if (suggestion.salaryDayPicks.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Top picks to beat Dec stress:',
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  for (final pick in suggestion.salaryDayPicks)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '₹$pick',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => onTickAmount(pick),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
