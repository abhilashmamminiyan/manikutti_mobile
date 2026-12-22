import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';

/// Color mapping for consistent category slices across charts and legends.
Color categoryColorFor(String category, int fallbackIndex) {
  switch (category) {
    case 'Home Loan':
      return const Color(0xFF006972);
    case 'Bills & Wi-Fi':
      return const Color(0xFF2563EB);
    case 'Recharge':
      return const Color(0xFF7C3AED);
    case 'Travel & Petrol':
      return const Color(0xFFD97706);
    case 'Food':
      return const Color(0xFFDC2626);
    case 'GF / Visit':
      return const Color(0xFFDB2777);
    case 'Shopping':
      return const Color(0xFF0891B2);
    case 'Health':
      return const Color(0xFF15803D);
    case 'Fun & Outing':
      return const Color(0xFFEA580C);
    default:
      const palette = [
        Color(0xFF475569),
        Color(0xFF0D9488),
        Color(0xFF4F46E5),
        Color(0xFFCA8A04),
      ];
      return palette[fallbackIndex % palette.length];
  }
}

/// Lightweight CustomPainter donut chart for monthly expenses by category.
class CategoryDonutChart extends StatelessWidget {
  const CategoryDonutChart({
    super.key,
    required this.totalsByCategory,
    required this.totalSpent,
  });

  final Map<String, double> totalsByCategory;
  final double totalSpent;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    if (totalsByCategory.isEmpty || totalSpent <= 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            Icon(
              Icons.pie_chart_outline,
              size: 42,
              color: Colors.grey.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 8),
            Text(
              'No expenses yet this month',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Your category donut chart will appear as soon as you log an expense.',
              style: textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final entries = totalsByCategory.entries.toList();
    final slices = <_DonutSlice>[
      for (var i = 0; i < entries.length; i++)
        _DonutSlice(
          label: entries[i].key,
          value: entries[i].value,
          color: categoryColorFor(entries[i].key, i),
        ),
    ];

    return Column(
      children: [
        SizedBox(
          height: 180,
          width: 180,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(180, 180),
                painter: _DonutPainter(slices: slices, total: totalSpent),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Total Spent', style: textTheme.bodySmall),
                  Text(
                    AppDateUtils.formatRupees(totalSpent),
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.expenseRed,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...slices.map((slice) {
          final pct = (slice.value / totalSpent) * 100;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: slice.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    slice.label,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  '${pct.toStringAsFixed(0)}%',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 78,
                  child: Text(
                    AppDateUtils.formatRupees(slice.value),
                    textAlign: TextAlign.right,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _DonutSlice {
  const _DonutSlice({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.slices, required this.total});

  final List<_DonutSlice> slices;
  final double total;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 24.0;
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    var startAngle = -math.pi / 2;
    final gap = slices.length > 1 ? 0.035 : 0.0;

    for (final slice in slices) {
      final sweep = (slice.value / total) * 2 * math.pi;
      final drawSweep = math.max(0.01, sweep - gap);
      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle + gap / 2, drawSweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.total != total || oldDelegate.slices != slices;
  }
}
