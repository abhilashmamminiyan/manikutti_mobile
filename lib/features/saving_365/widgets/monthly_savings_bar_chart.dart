import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/models/saving_365_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';

/// Compact 12-month bar chart comparing saved totals against the balanced
/// ₹5,566/month target so users can visually see stress staying evenly spread.
class MonthlySavingsBarChart extends StatelessWidget {
  const MonthlySavingsBarChart({super.key, required this.monthlyTotals});

  final List<int> monthlyTotals;

  static const List<String> _months = [
    'J',
    'F',
    'M',
    'A',
    'M',
    'J',
    'J',
    'A',
    'S',
    'O',
    'N',
    'D',
  ];

  @override
  Widget build(BuildContext context) {
    final target = Saving365Constants.balancedMonthlyTarget;
    final maxVal = math.max(
      target * 1.15,
      monthlyTotals.fold<int>(0, math.max).toDouble(),
    );
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Monthly Balance (Jan–Dec)',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Target ${AppDateUtils.formatRupees(target.roundToDouble())}/mo',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppTheme.brandTeal,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 112,
              child: CustomPaint(
                size: const Size(double.infinity, 112),
                painter: _MonthlyBarsPainter(
                  totals: monthlyTotals,
                  target: target,
                  maxVal: maxVal,
                  barColor: AppTheme.brandTeal,
                  completedColor: AppTheme.incomeGreen,
                  trackColor: AppTheme.brandTeal.withValues(alpha: 0.10),
                  targetLineColor: const Color(0xFFD97706),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: _months
                  .map(
                    (label) => Expanded(
                      child: Center(
                        child: Text(
                          label,
                          style: textTheme.bodySmall?.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyBarsPainter extends CustomPainter {
  _MonthlyBarsPainter({
    required this.totals,
    required this.target,
    required this.maxVal,
    required this.barColor,
    required this.completedColor,
    required this.trackColor,
    required this.targetLineColor,
  });

  final List<int> totals;
  final double target;
  final double maxVal;
  final Color barColor;
  final Color completedColor;
  final Color trackColor;
  final Color targetLineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final safeMax = maxVal <= 0 ? 1.0 : maxVal;
    final slotWidth = size.width / 12;
    final barWidth = math.min(20.0, slotWidth * 0.58);
    final trackPaint = Paint()..color = trackColor;

    for (var i = 0; i < 12; i++) {
      final value = i < totals.length ? totals[i].toDouble() : 0.0;
      final left = i * slotWidth + (slotWidth - barWidth) / 2;
      final trackRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 0, barWidth, size.height),
        const Radius.circular(6),
      );
      canvas.drawRRect(trackRect, trackPaint);

      if (value > 0) {
        final barHeight = (value / safeMax).clamp(0.0, 1.0) * size.height;
        final barPaint = Paint()
          ..color = value >= target ? completedColor : barColor;
        final barRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(left, size.height - barHeight, barWidth, barHeight),
          const Radius.circular(6),
        );
        canvas.drawRRect(barRect, barPaint);
      }
    }

    // Dashed balanced monthly target line.
    final targetY =
        size.height - (target / safeMax).clamp(0.0, 1.0) * size.height;
    final dashPaint = Paint()
      ..color = targetLineColor.withValues(alpha: 0.75)
      ..strokeWidth = 1.4;
    const dashWidth = 5.0;
    const dashGap = 4.0;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, targetY),
        Offset(math.min(x + dashWidth, size.width), targetY),
        dashPaint,
      );
      x += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _MonthlyBarsPainter oldDelegate) {
    return oldDelegate.totals != totals || oldDelegate.maxVal != maxVal;
  }
}
