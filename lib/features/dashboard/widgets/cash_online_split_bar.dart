import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';

/// Displays Cash (Hand) vs Online balance progress bars when income is logged,
/// or falls back to a stacked spending-ratio bar when only expenses exist.
class CashOnlineSplitBar extends StatelessWidget {
  const CashOnlineSplitBar({
    super.key,
    required this.cashSpent,
    required this.onlineSpent,
    this.cashIncome = 0,
    this.onlineIncome = 0,
  });

  final double cashSpent;
  final double onlineSpent;
  final double cashIncome;
  final double onlineIncome;

  @override
  Widget build(BuildContext context) {
    final totalIncome = cashIncome + onlineIncome;
    final totalSpent = cashSpent + onlineSpent;
    final textTheme = Theme.of(context).textTheme;

    if (totalIncome > 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ModeBalanceProgress(
            icon: Icons.payments_outlined,
            label: 'Cash (In Hand)',
            income: cashIncome,
            spent: cashSpent,
            color: AppTheme.cashAmber,
          ),
          const SizedBox(height: 14),
          _ModeBalanceProgress(
            icon: Icons.qr_code_2_outlined,
            label: 'Online (Account)',
            income: onlineIncome,
            spent: onlineSpent,
            color: AppTheme.onlineBlue,
          ),
          if (totalSpent > 0) ...[
            const SizedBox(height: 10),
            Text(
              'Spending mix: Cash ${((cashSpent / totalSpent) * 100).toStringAsFixed(0)}% · Online ${((onlineSpent / totalSpent) * 100).toStringAsFixed(0)}%',
              style: textTheme.bodySmall?.copyWith(
                color: textTheme.bodySmall?.color?.withValues(alpha: 0.75),
              ),
            ),
          ],
        ],
      );
    }

    if (totalSpent <= 0) {
      return Text(
        'Cash vs. Online split will show once expenses are recorded.',
        style: textTheme.bodySmall,
      );
    }

    final cashPct = (cashSpent / totalSpent) * 100;
    final onlinePct = 100 - cashPct;
    final cashFlex = mathMaxOne((cashPct * 10).round());
    final onlineFlex = mathMaxOne((onlinePct * 10).round());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 14,
            child: Row(
              children: [
                if (cashSpent > 0)
                  Expanded(
                    flex: cashFlex,
                    child: Container(color: AppTheme.cashAmber),
                  ),
                if (onlineSpent > 0)
                  Expanded(
                    flex: onlineFlex,
                    child: Container(color: AppTheme.onlineBlue),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ModeStat(
                icon: Icons.payments_outlined,
                label: 'Cash (${cashPct.toStringAsFixed(0)}%)',
                amount: AppDateUtils.formatRupees(cashSpent),
                color: AppTheme.cashAmber,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ModeStat(
                icon: Icons.qr_code_2_outlined,
                label: 'Online (${onlinePct.toStringAsFixed(0)}%)',
                amount: AppDateUtils.formatRupees(onlineSpent),
                color: AppTheme.onlineBlue,
                alignEnd: true,
              ),
            ),
          ],
        ),
      ],
    );
  }

  int mathMaxOne(int value) => value < 1 ? 1 : value;
}

class _ModeBalanceProgress extends StatelessWidget {
  const _ModeBalanceProgress({
    required this.icon,
    required this.label,
    required this.income,
    required this.spent,
    required this.color,
  });

  final IconData icon;
  final String label;
  final double income;
  final double spent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final remaining = income - spent;
    final isNegative = remaining < 0;
    final accent = isNegative ? AppTheme.expenseRed : color;
    final ratio = income > 0
        ? (spent / income).clamp(0.0, 1.0)
        : (spent > 0 ? 1.0 : 0.0);
    final pctUsed = income > 0
        ? ((spent / income) * 100).round()
        : (spent > 0 ? 100 : 0);

    final subtitle = income > 0
        ? '${AppDateUtils.formatRupees(spent)} of ${AppDateUtils.formatRupees(income)} used ($pctUsed%)'
        : '${AppDateUtils.formatRupees(spent)} spent (no income added)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${AppDateUtils.formatRupees(remaining)} left',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 9,
            backgroundColor: accent.withValues(alpha: 0.14),
            valueColor: AlwaysStoppedAnimation<Color>(accent),
          ),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: textTheme.bodySmall),
      ],
    );
  }
}

class _ModeStat extends StatelessWidget {
  const _ModeStat({
    required this.icon,
    required this.label,
    required this.amount,
    required this.color,
    this.alignEnd = false,
  });

  final IconData icon;
  final String label;
  final String amount;
  final Color color;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: alignEnd
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          amount,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}
