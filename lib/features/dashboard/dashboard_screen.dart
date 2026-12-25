import 'package:flutter/material.dart';

import '../../core/permissions/app_permissions.dart';
import '../../core/services/salary_settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../bill_maker/bill_maker_screen.dart';
import '../daily_log/add_edit_daily_log_screen.dart';
import '../daily_log/daily_log_controller.dart';
import '../fixed_bills/fixed_bills_controller.dart';
import '../money/add_edit_transaction_screen.dart';
import '../money/money_controller.dart';
import 'widgets/cash_online_split_bar.dart';
import 'widgets/category_donut_chart.dart';

/// Home dashboard with live monthly diagrams (no running balance tracking).
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, this.onNavigateTab});

  final ValueChanged<int>? onNavigateTab;

  DateTime _defaultDateForSelectedMonth() {
    final month = MoneyController.instance.selectedMonth;
    final now = DateTime.now();
    if (month.year == now.year && month.month == now.month) return now;
    return DateTime(month.year, month.month, 1, 10);
  }

  Future<void> _openMoneyForm(BuildContext context, String type) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddEditTransactionScreen(
          initialType: type,
          defaultDate: _defaultDateForSelectedMonth(),
        ),
      ),
    );
  }

  Future<void> _openDiaryForm(BuildContext context) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            AddEditDailyLogScreen(defaultDate: _defaultDateForSelectedMonth()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final money = MoneyController.instance;
    final bills = FixedBillsController.instance;
    final diary = DailyLogController.instance;
    final salarySettings = SalarySettingsService.instance;
    final role = PermissionService.instance.currentRole;
    final canMoney = PermissionService.instance.can(AppPermission.manageMoney);
    final canDiary = PermissionService.instance.can(
      AppPermission.manageDailyLog,
    );

    return ListenableBuilder(
      listenable: Listenable.merge([money, bills, diary, salarySettings]),
      builder: (context, _) {
        final summary = money.summary;
        final fixedProgress = FixedBillsProgress.compute(
          bills.activeBills,
          money.entries,
        );
        final planBuffer =
            salarySettings.basicSalary - fixedProgress.totalExpected;
        final textTheme = Theme.of(context).textTheme;
        final netColor = summary.net >= 0
            ? AppTheme.brandTeal
            : AppTheme.expenseRed;

        return RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              money.loadMonth(),
              bills.loadBills(),
              diary.loadMonth(money.selectedMonth),
            ]);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: 'Previous month',
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () {
                          money.previousMonth();
                          diary.previousMonth();
                        },
                      ),
                      Column(
                        children: [
                          Text(
                            AppDateUtils.formatMonth(money.selectedMonth),
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(role.label, style: textTheme.bodySmall),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Next month',
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () {
                          money.nextMonth();
                          diary.nextMonth();
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (canMoney || canDiary) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (canMoney)
                      Expanded(
                        child: _QuickActionButton(
                          icon: Icons.remove_circle_outline,
                          label: '+ Expense',
                          color: AppTheme.expenseRed,
                          onTap: () => _openMoneyForm(context, 'expense'),
                        ),
                      ),
                    if (canMoney) const SizedBox(width: 8),
                    if (canMoney)
                      Expanded(
                        child: _QuickActionButton(
                          icon: Icons.add_circle_outline,
                          label: '+ Income',
                          color: AppTheme.incomeGreen,
                          onTap: () => _openMoneyForm(context, 'income'),
                        ),
                      ),
                    if (canMoney && canDiary) const SizedBox(width: 8),
                    if (canDiary)
                      Expanded(
                        child: _QuickActionButton(
                          icon: Icons.event_note_outlined,
                          label: '+ Activity',
                          color: AppTheme.brandTeal,
                          onTap: () => _openDiaryForm(context),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              _BillMakerBannerButton(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BillMakerScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Monthly Income vs. Expense',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _StatBox(
                              label: 'Income',
                              value: AppDateUtils.formatRupees(
                                summary.totalIncome,
                              ),
                              color: AppTheme.incomeGreen,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _StatBox(
                              label: 'Expense',
                              value: AppDateUtils.formatRupees(
                                summary.totalExpense,
                              ),
                              color: AppTheme.expenseRed,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _StatBox(
                              label: 'Net',
                              value: AppDateUtils.formatRupees(summary.net),
                              color: netColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _InfoPill(
                            text:
                                'Salary ${AppDateUtils.formatRupees(summary.salaryIncome)}',
                            color: AppTheme.incomeGreen,
                          ),
                          if (summary.bonusIncome > 0)
                            _InfoPill(
                              text:
                                  'Bonus ${AppDateUtils.formatRupees(summary.bonusIncome)}',
                              color: const Color(0xFF7C3AED),
                            ),
                          _InfoPill(
                            text:
                                'Plan buffer ${AppDateUtils.formatRupees(planBuffer)}',
                            color: AppTheme.brandTeal,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cash vs. Online Spending',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      CashOnlineSplitBar(
                        cashSpent: summary.cashSpent,
                        onlineSpent: summary.onlineSpent,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Spending by Category',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (onNavigateTab != null)
                            TextButton(
                              onPressed: () => onNavigateTab!(1),
                              child: const Text('See All'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      CategoryDonutChart(
                        totalsByCategory: summary.expenseByCategory,
                        totalSpent: summary.totalExpense,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Fixed Bills (${fixedProgress.paidCount}/${fixedProgress.totalCount})',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (onNavigateTab != null)
                            TextButton(
                              onPressed: () => onNavigateTab!(2),
                              child: const Text('Manage'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: fixedProgress.ratio,
                          minHeight: 8,
                          backgroundColor: AppTheme.brandTeal.withValues(
                            alpha: 0.12,
                          ),
                          valueColor: AlwaysStoppedAnimation(
                            fixedProgress.paidCount ==
                                        fixedProgress.totalCount &&
                                    fixedProgress.totalCount > 0
                                ? AppTheme.incomeGreen
                                : AppTheme.brandTeal,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${AppDateUtils.formatRupees(fixedProgress.totalPaid)} paid of ${AppDateUtils.formatRupees(fixedProgress.totalExpected)}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  onTap: onNavigateTab != null ? () => onNavigateTab!(3) : null,
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.brandTeal.withValues(alpha: 0.12),
                    child: const Icon(
                      Icons.event_note_outlined,
                      color: AppTheme.brandTeal,
                    ),
                  ),
                  title: const Text(
                    '2027 Daily Diary',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    diary.entries.isEmpty
                        ? 'No activities logged this month yet.'
                        : '${diary.entries.length} activities • ${diary.uniqueLocations.length} places visited\nLatest: ${diary.entries.first.activityTitle}',
                  ),
                  isThreeLine: diary.entries.isNotEmpty,
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BillMakerBannerButton extends StatelessWidget {
  const _BillMakerBannerButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.brandTeal.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: const Key('dashboard_bill_maker_button'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppTheme.brandTeal.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/icons/play_store_512.png',
                  width: 34,
                  height: 34,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.receipt_long,
                    color: AppTheme.brandTeal,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bill Maker — Grocery & Veg Receipt',
                      style: TextStyle(
                        color: AppTheme.brandTeal,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Add items, qty & price • Share on WhatsApp',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.receipt_long_outlined,
                color: AppTheme.brandTeal,
                size: 20,
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.chevron_right,
                color: AppTheme.brandTeal,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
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
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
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

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
