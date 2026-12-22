import 'package:flutter/material.dart';

import '../../core/constants/v1_defaults.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';

class FixedBillsScreen extends StatelessWidget {
  const FixedBillsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Monthly Fixed Total', style: textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(
                      AppDateUtils.formatRupees(V1Defaults.totalFixedMonthly),
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppTheme.brandTeal,
                      ),
                    ),
                  ],
                ),
                Chip(label: Text('${V1Defaults.fixedBills.length} bills')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...V1Defaults.fixedBills.map(
          (bill) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppTheme.brandTeal.withValues(alpha: 0.12),
                  child: const Icon(
                    Icons.receipt_outlined,
                    color: AppTheme.brandTeal,
                  ),
                ),
                title: Text(
                  bill.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text('${bill.category} • Due day ${bill.dueDay}'),
                trailing: Text(
                  AppDateUtils.formatRupees(bill.amount),
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
