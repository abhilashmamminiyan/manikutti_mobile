import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';

/// Stacked horizontal split bar comparing Cash (Hand) vs Online spending.
class CashOnlineSplitBar extends StatelessWidget {
  const CashOnlineSplitBar({
    super.key,
    required this.cashSpent,
    required this.onlineSpent,
  });

  final double cashSpent;
  final double onlineSpent;

  @override
  Widget build(BuildContext context) {
    final total = cashSpent + onlineSpent;
    final textTheme = Theme.of(context).textTheme;

    if (total <= 0) {
      return Text(
        'Cash vs. Online split will show once expenses are recorded.',
        style: textTheme.bodySmall,
      );
    }

    final cashPct = (cashSpent / total) * 100;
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
