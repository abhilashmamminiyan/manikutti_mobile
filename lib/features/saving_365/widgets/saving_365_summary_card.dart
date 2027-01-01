import 'package:flutter/material.dart';

import '../../../core/models/saving_365_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';

/// Hero summary card displaying total progress, saved/remaining amounts,
/// days left, and remaining ₹300+ high-stress boxes.
class Saving365SummaryCard extends StatelessWidget {
  const Saving365SummaryCard({super.key, required this.summary});

  final Saving365Summary summary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final pct = (summary.progressRatio * 100).clamp(0, 100);
    final ringColor = summary.isCompleted
        ? AppTheme.incomeGreen
        : AppTheme.brandTeal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 68,
                  height: 68,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 68,
                        height: 68,
                        child: CircularProgressIndicator(
                          value: summary.progressRatio.clamp(0.0, 1.0),
                          strokeWidth: 7,
                          strokeCap: StrokeCap.round,
                          backgroundColor: AppTheme.brandTeal.withValues(
                            alpha: 0.12,
                          ),
                          valueColor: AlwaysStoppedAnimation(ringColor),
                        ),
                      ),
                      Text(
                        '${pct.toStringAsFixed(pct >= 10 || pct == 0 ? 0 : 1)}%',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: ringColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${summary.year} Savings Goal',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${AppDateUtils.formatRupees(summary.savedAmount.toDouble())} of ${AppDateUtils.formatRupees(Saving365Constants.totalTarget.toDouble())}',
                        style: textTheme.bodyMedium?.copyWith(
                          color: ringColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${summary.savedCount}/365 boxes ticked • ${summary.calendarDaysLeft} calendar days left',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MiniStatBox(
                    label: 'Saved',
                    value: AppDateUtils.formatRupees(
                      summary.savedAmount.toDouble(),
                    ),
                    color: AppTheme.incomeGreen,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniStatBox(
                    label: 'Remaining',
                    value: AppDateUtils.formatRupees(
                      summary.remainingAmount.toDouble(),
                    ),
                    color: AppTheme.brandTeal,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniStatBox(
                    label: 'Days Left',
                    value: '${summary.remainingCount}',
                    color: summary.isCompleted
                        ? AppTheme.incomeGreen
                        : const Color(0xFFD97706),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _StatusPill(
                  icon: summary.allHighTierCleared
                      ? Icons.verified_outlined
                      : Icons.local_fire_department_outlined,
                  label: summary.allHighTierCleared
                      ? 'All ₹300+ days cleared!'
                      : '₹300+ left: ${summary.highTierRemainingCount} (${AppDateUtils.formatRupees(summary.highTierRemainingAmount.toDouble())})',
                  color: summary.allHighTierCleared
                      ? AppTheme.incomeGreen
                      : AppTheme.expenseRed,
                ),
                if (!summary.isCompleted)
                  _StatusPill(
                    icon: Icons.speed_outlined,
                    label:
                        'Avg needed: ${AppDateUtils.formatRupees(summary.avgNeededPerRemainingDay.roundToDouble())}/day',
                    color: AppTheme.brandTeal,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStatBox extends StatelessWidget {
  const _MiniStatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
