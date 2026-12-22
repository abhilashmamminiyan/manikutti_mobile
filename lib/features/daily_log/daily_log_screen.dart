import 'package:flutter/material.dart';

import '../../core/models/daily_log_entry.dart';
import '../../core/models/transaction_entry.dart';
import '../../core/permissions/app_permissions.dart';
import '../../core/services/custom_options_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../money/money_controller.dart';
import 'add_edit_daily_log_screen.dart';
import 'daily_log_controller.dart';

/// 2027 daily timeline for activities, events, and locations visited.
class DailyLogScreen extends StatefulWidget {
  const DailyLogScreen({super.key});

  @override
  State<DailyLogScreen> createState() => _DailyLogScreenState();
}

class _DailyLogScreenState extends State<DailyLogScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openForm({DailyLogEntry? existing}) async {
    final controller = DailyLogController.instance;
    final month = controller.selectedMonth;
    final day =
        controller.selectedDay ??
        ((month.year == DateTime.now().year &&
                month.month == DateTime.now().month)
            ? DateTime.now().day
            : 1);
    final defaultDate = DateTime(month.year, month.month, day, 10);

    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            AddEditDailyLogScreen(existing: existing, defaultDate: defaultDate),
      ),
    );
  }

  IconData _eventIcon(String eventType) {
    switch (eventType) {
      case 'Work':
        return Icons.work_outline;
      case 'Travel':
        return Icons.directions_bike_outlined;
      case 'Visit':
        return Icons.favorite_outline;
      case 'Outing':
        return Icons.celebration_outlined;
      case 'Personal':
        return Icons.person_outline;
      default:
        return Icons.event_note_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = DailyLogController.instance;
    final moneyController = MoneyController.instance;
    final optionsService = CustomOptionsService.instance;
    final canEdit = PermissionService.instance.can(
      AppPermission.manageDailyLog,
    );

    return Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([
          controller,
          moneyController,
          optionsService,
        ]),
        builder: (context, _) {
          final items = controller.filteredEntries;
          final loggedDays = controller.loggedDays;
          final txById = <String, TransactionEntry>{
            for (final tx in moneyController.entries) tx.id: tx,
          };

          return RefreshIndicator(
            onRefresh: () => controller.loadMonth(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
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
                          onPressed: controller.previousMonth,
                        ),
                        Column(
                          children: [
                            Text(
                              AppDateUtils.formatMonth(
                                controller.selectedMonth,
                              ),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${controller.entries.length} logs • ${controller.uniqueLocations.length} places',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        IconButton(
                          tooltip: 'Next month',
                          icon: const Icon(Icons.chevron_right),
                          onPressed: controller.nextMonth,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _DayStrip(
                  daysInMonth: controller.daysInSelectedMonth,
                  selectedDay: controller.selectedDay,
                  loggedDays: loggedDays,
                  onSelectDay: controller.selectDay,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchController,
                  onChanged: controller.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Search activity, place, or note...',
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
                            controller.eventTypeFilter == null &&
                            controller.selectedDay == null,
                        onSelected: (_) {
                          _searchController.clear();
                          controller.clearFilters();
                        },
                      ),
                      ...optionsService
                          .optionsFor(OptionGroup.eventType)
                          .map(
                            (type) => Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: FilterChip(
                                label: Text(type),
                                selected: controller.eventTypeFilter == type,
                                onSelected: (_) =>
                                    controller.setEventTypeFilter(type),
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
                else if (items.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.event_note_outlined,
                            size: 40,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            controller.entries.isEmpty
                                ? 'No diary entries yet this month'
                                : 'No activities match your filter',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Log where you went, what you did, and optionally link what you spent.',
                            style: Theme.of(context).textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                          if (canEdit && controller.entries.isEmpty) ...[
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.brandTeal,
                              ),
                              onPressed: () => _openForm(),
                              icon: const Icon(Icons.add),
                              label: const Text('Log First Activity'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                else
                  ...items.map((entry) {
                    final linkedTx = entry.linkedTransactionId != null
                        ? txById[entry.linkedTransactionId]
                        : null;
                    final subtitleParts = <String>[
                      AppDateUtils.formatDay(
                        AppDateUtils.fromUtcIso(entry.dateUtc),
                      ),
                      entry.eventType,
                      if (entry.location.isNotEmpty) entry.location,
                    ];

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          onTap: canEdit
                              ? () => _openForm(existing: entry)
                              : null,
                          leading: CircleAvatar(
                            backgroundColor: AppTheme.brandTeal.withValues(
                              alpha: 0.12,
                            ),
                            child: Icon(
                              _eventIcon(entry.eventType),
                              color: AppTheme.brandTeal,
                            ),
                          ),
                          title: Text(
                            entry.activityTitle,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(subtitleParts.join(' • ')),
                              if (entry.note.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    entry.note,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                            ],
                          ),
                          trailing: linkedTx == null
                              ? null
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      AppDateUtils.formatRupees(
                                        linkedTx.amount,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.expenseRed,
                                      ),
                                    ),
                                    Text(
                                      linkedTx.paymentMode,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: linkedTx.isCash
                                            ? AppTheme.cashAmber
                                            : AppTheme.onlineBlue,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              heroTag: 'diary_add_fab',
              onPressed: () => _openForm(),
              backgroundColor: AppTheme.brandTeal,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Log'),
            )
          : null,
    );
  }
}

class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.daysInMonth,
    required this.selectedDay,
    required this.loggedDays,
    required this.onSelectDay,
  });

  final int daysInMonth;
  final int? selectedDay;
  final Set<int> loggedDays;
  final ValueChanged<int?> onSelectDay;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: daysInMonth + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          if (index == 0) {
            final isAll = selectedDay == null;
            return ChoiceChip(
              label: const Text('All Days'),
              selected: isAll,
              onSelected: (_) => onSelectDay(null),
            );
          }

          final day = index;
          final isSelected = selectedDay == day;
          final hasLog = loggedDays.contains(day);

          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelectDay(day),
            child: Container(
              width: 44,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppTheme.brandTeal
                    : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? AppTheme.brandTeal
                      : Colors.grey.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$day',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : null,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hasLog
                          ? (isSelected ? Colors.white : AppTheme.brandTeal)
                          : Colors.transparent,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
