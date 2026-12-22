import 'package:flutter/material.dart';

import '../../core/models/transaction_entry.dart';
import '../../core/permissions/app_permissions.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import 'add_edit_transaction_screen.dart';
import 'money_controller.dart';

/// Monthly Income & Expense ledger (no running wallet/bank balance).
class MoneyScreen extends StatefulWidget {
  const MoneyScreen({super.key});

  @override
  State<MoneyScreen> createState() => _MoneyScreenState();
}

class _MoneyScreenState extends State<MoneyScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openForm({TransactionEntry? existing}) async {
    final controller = MoneyController.instance;
    final now = DateTime.now();
    final sameMonth =
        controller.selectedMonth.year == now.year &&
        controller.selectedMonth.month == now.month;
    final defaultDate = sameMonth
        ? now
        : DateTime(
            controller.selectedMonth.year,
            controller.selectedMonth.month,
            1,
          );

    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddEditTransactionScreen(
          existing: existing,
          defaultDate: defaultDate,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = MoneyController.instance;
    final canEdit = PermissionService.instance.can(AppPermission.manageMoney);

    return Scaffold(
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final summary = controller.summary;
          final items = controller.filteredEntries;
          final categories = controller.activeExpenseCategories;

          return RefreshIndicator(
            onRefresh: () => controller.loadMonth(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                _MonthHeader(
                  month: controller.selectedMonth,
                  onPrev: controller.previousMonth,
                  onNext: controller.nextMonth,
                ),
                const SizedBox(height: 12),
                _MonthlySummaryCard(summary: summary),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: controller.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Search note, category, location...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: controller.searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _searchController.clear();
                              controller.setSearchQuery('');
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: Theme.of(context).cardColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All'),
                        selected:
                            controller.typeFilter == MoneyTypeFilter.all &&
                            controller.modeFilter == null &&
                            controller.categoryFilter == null,
                        onSelected: (_) => controller.clearFilters(),
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        label: const Text('Income'),
                        selected:
                            controller.typeFilter == MoneyTypeFilter.income,
                        onSelected: (_) =>
                            controller.setTypeFilter(MoneyTypeFilter.income),
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        label: const Text('Expense'),
                        selected:
                            controller.typeFilter == MoneyTypeFilter.expense,
                        onSelected: (_) =>
                            controller.setTypeFilter(MoneyTypeFilter.expense),
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        label: const Text('Cash'),
                        selected: controller.modeFilter == 'Cash',
                        onSelected: (_) => controller.setModeFilter('Cash'),
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        label: const Text('Online'),
                        selected: controller.modeFilter == 'Online',
                        onSelected: (_) => controller.setModeFilter('Online'),
                      ),
                      ...categories.map(
                        (cat) => Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: FilterChip(
                            label: Text(cat),
                            selected: controller.categoryFilter == cat,
                            onSelected: (_) =>
                                controller.setCategoryFilter(cat),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (controller.isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (controller.error != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(controller.error!),
                    ),
                  )
                else if (items.isEmpty)
                  _EmptyState(
                    hasAnyEntries: controller.entries.isNotEmpty,
                    onClearFilters: () {
                      _searchController.clear();
                      controller.clearFilters();
                    },
                    onAdd: canEdit ? () => _openForm() : null,
                  )
                else
                  ...items.map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _TransactionTile(
                        entry: entry,
                        onTap: canEdit
                            ? () => _openForm(existing: entry)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              heroTag: 'money_add_fab',
              onPressed: () => _openForm(),
              backgroundColor: AppTheme.brandTeal,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Add'),
            )
          : null,
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.onPrev,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Previous month',
              icon: const Icon(Icons.chevron_left),
              onPressed: onPrev,
            ),
            Text(
              AppDateUtils.formatMonth(month),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            IconButton(
              tooltip: 'Next month',
              icon: const Icon(Icons.chevron_right),
              onPressed: onNext,
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlySummaryCard extends StatelessWidget {
  const _MonthlySummaryCard({required this.summary});

  final MonthlySummary summary;

  @override
  Widget build(BuildContext context) {
    final netColor = summary.net >= 0
        ? AppTheme.brandTeal
        : AppTheme.expenseRed;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    label: 'Income',
                    value: AppDateUtils.formatRupees(summary.totalIncome),
                    color: AppTheme.incomeGreen,
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Expense',
                    value: AppDateUtils.formatRupees(summary.totalExpense),
                    color: AppTheme.expenseRed,
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Net',
                    value: AppDateUtils.formatRupees(summary.net),
                    color: netColor,
                  ),
                ),
              ],
            ),
            if (summary.totalExpense > 0 || summary.bonusIncome > 0) ...[
              const Divider(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  _TinyPill(
                    icon: Icons.payments_outlined,
                    label:
                        'Cash ${AppDateUtils.formatRupees(summary.cashSpent)}',
                    color: AppTheme.cashAmber,
                  ),
                  _TinyPill(
                    icon: Icons.qr_code_2_outlined,
                    label:
                        'Online ${AppDateUtils.formatRupees(summary.onlineSpent)}',
                    color: AppTheme.onlineBlue,
                  ),
                  if (summary.bonusIncome > 0)
                    _TinyPill(
                      icon: Icons.star_outline,
                      label:
                          'Bonus ${AppDateUtils.formatRupees(summary.bonusIncome)}',
                      color: AppTheme.incomeGreen,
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

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _TinyPill extends StatelessWidget {
  const _TinyPill({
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.entry, this.onTap});

  final TransactionEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isIncome = entry.isIncome;
    final color = isIncome ? AppTheme.incomeGreen : AppTheme.expenseRed;
    final modeColor = entry.isCash ? AppTheme.cashAmber : AppTheme.onlineBlue;

    final subtitleParts = <String>[
      AppDateUtils.formatDay(entry.localDate),
      if (isIncome) entry.incomeKind ?? 'Income' else entry.category,
      if (entry.location.isNotEmpty) entry.location,
    ];

    return Card(
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(
            isIncome ? Icons.arrow_downward : Icons.arrow_upward,
            color: color,
          ),
        ),
        title: Text(
          entry.displayTitle,
          style: const TextStyle(fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              subtitleParts.join(' • '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  entry.paymentMode,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: modeColor,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  entry.synced == 1
                      ? Icons.cloud_done_outlined
                      : Icons.offline_pin_outlined,
                  size: 13,
                  color: Colors.grey,
                ),
              ],
            ),
          ],
        ),
        trailing: Text(
          '${isIncome ? '+' : '-'}${AppDateUtils.formatRupees(entry.amount)}',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.hasAnyEntries,
    required this.onClearFilters,
    this.onAdd,
  });

  final bool hasAnyEntries;
  final VoidCallback onClearFilters;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              hasAnyEntries
                  ? Icons.filter_alt_off_outlined
                  : Icons.inbox_outlined,
              size: 40,
              color: Colors.grey,
            ),
            const SizedBox(height: 8),
            Text(
              hasAnyEntries
                  ? 'No entries match your filters'
                  : 'No entries logged for this month yet',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              hasAnyEntries
                  ? 'Try clearing filters or search text.'
                  : 'Tap + Add to record your salary, bonus, or cash/online spending.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            if (hasAnyEntries)
              TextButton(
                onPressed: onClearFilters,
                child: const Text('Clear Filters'),
              )
            else if (onAdd != null)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.brandTeal,
                ),
                onPressed: onAdd,
                icon: const Icon(Icons.add),
                label: const Text('Add First Entry'),
              ),
          ],
        ),
      ),
    );
  }
}
