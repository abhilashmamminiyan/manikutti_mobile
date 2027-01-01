import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/saving_365_models.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/saving_365_reminder_service.dart';
import '../../core/services/saving_365_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../money/money_controller.dart';
import 'widgets/monthly_savings_bar_chart.dart';
import 'widgets/salary_day_suggestion_card.dart';
import 'widgets/saving_365_summary_card.dart';

/// Standalone **Saving 365 Challenge** screen routed from DashboardScreen.
///
/// Features:
/// - Hero progress ring, saved/remaining/days-left stats, ₹300+ stress tracker
/// - Smart daily suggestion based on available balance (live from Money net or
///   custom override) and editable salary-day window (default days 1–7)
/// - Classic ₹1 → ₹365 responsive scrollable grid (with Big-First toggle,
///   filters, range quick-jump, haptic feedback, and Undo SnackBar)
/// - Offline-first persistence with Google Sheets sync (`Saving_365_2027`)
class Saving365Screen extends StatefulWidget {
  const Saving365Screen({super.key});

  @override
  State<Saving365Screen> createState() => _Saving365ScreenState();
}

class _Saving365ScreenState extends State<Saving365Screen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _gridSectionKey = GlobalKey();

  Saving365Filter _filter = Saving365Filter.all;
  Saving365Sort _sort = Saving365Sort.ascending; // Classic 1 -> 365 default
  int? _rangeStart; // null = full 1..365
  int? _highlightedAmount;
  bool _showMonthlyChart = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<int> _visibleAmounts(Saving365Service service) {
    final list = <int>[];
    final start = _rangeStart ?? 1;
    final end = _rangeStart == null
        ? Saving365Constants.totalDays
        : (_rangeStart! == 301 ? 365 : _rangeStart! + 99);

    for (var amt = start; amt <= end; amt++) {
      final ticked = service.isTicked(amt);
      switch (_filter) {
        case Saving365Filter.all:
          list.add(amt);
        case Saving365Filter.remaining:
          if (!ticked) list.add(amt);
        case Saving365Filter.saved:
          if (ticked) list.add(amt);
        case Saving365Filter.highTier:
          if (amt >= Saving365Constants.highTierThreshold) list.add(amt);
      }
    }

    if (_sort == Saving365Sort.descending) {
      return list.reversed.toList();
    }
    return list;
  }

  Future<void> _toggleAmount(int amount) async {
    final service = Saving365Service.instance;
    HapticFeedback.lightImpact();

    if (service.isTicked(amount)) {
      final removed = await service.untickAmount(amount);
      if (!mounted || removed == null) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Unticked ₹$amount'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                service.restoreTick(removed);
              },
            ),
          ),
        );
    } else {
      await service.tickAmount(amount);
      if (!mounted) return;
      setState(() {
        if (_highlightedAmount == amount) _highlightedAmount = null;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Saved ₹$amount! Great job!'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                service.untickAmount(amount);
              },
            ),
          ),
        );
    }
  }

  void _highlightAndScrollTo(int amount) {
    setState(() {
      _filter = Saving365Filter.all;
      if (amount <= 100) {
        _rangeStart = 1;
      } else if (amount <= 200) {
        _rangeStart = 101;
      } else if (amount <= 300) {
        _rangeStart = 201;
      } else {
        _rangeStart = 301;
      }
      _highlightedAmount = amount;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _gridSectionKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _syncNow() async {
    if (!AuthService.instance.isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sign in from Settings to sync Saving 365 to Google Sheets.',
          ),
        ),
      );
      return;
    }
    try {
      await SyncService.instance.syncNow();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Synced with Saving_365_2027 sheet!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _editBalanceOverride(double currentLiveNet) async {
    final service = Saving365Service.instance;
    final controller = TextEditingController(
      text: (service.balanceOverride ?? currentLiveNet).round().toString(),
    );

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Available Balance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Used to suggest today\'s saving amount. Live Money net is ${AppDateUtils.formatRupees(currentLiveNet)}.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                prefixText: '₹ ',
                labelText: 'Custom available balance',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('reset'),
            child: const Text('Use Live Net'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (result == 'reset') {
      await service.setBalanceOverride(null);
    } else if (result != null && result.isNotEmpty) {
      final parsed = double.tryParse(result.replaceAll(',', ''));
      if (parsed != null) {
        await service.setBalanceOverride(parsed);
      }
    }
  }

  Future<void> _editSalaryDay() async {
    final service = Saving365Service.instance;
    var selected = service.salaryDay;

    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Salary Day'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'We highlight big ₹300+ savings tips for ${Saving365Constants.salaryWindowLength} days starting on your salary date.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text('Day of month:'),
                  const Spacer(),
                  DropdownButton<int>(
                    value: selected,
                    items: List.generate(28, (i) => i + 1)
                        .map(
                          (day) => DropdownMenuItem(
                            value: day,
                            child: Text('Day $day'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selected = value);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(selected),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (picked != null) {
      await service.setSalaryDay(picked);
    }
  }

  Future<void> _showDetailSheet(int amount) async {
    final service = Saving365Service.instance;
    final tick = service.getTick(amount);
    final noteController = TextEditingController(text: tick?.note ?? '');
    final tierLabel = amount >= 300
        ? 'High Stress (₹300+)'
        : amount >= 201
        ? 'Moderate (₹201–₹299)'
        : amount >= 101
        ? 'Medium (₹101–₹200)'
        : 'Easy (₹1–₹100)';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '₹$amount Box',
                  style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 10),
                Chip(label: Text(tierLabel)),
              ],
            ),
            if (tick != null) ...[
              const SizedBox(height: 6),
              Text(
                'Saved on ${_formatSavedDate(tick.savedDateUtc)}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    tick.synced
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_upload_outlined,
                    size: 14,
                    color: tick.synced
                        ? AppTheme.incomeGreen
                        : const Color(0xFFD97706),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    tick.synced ? 'Backed up to Google Sheet' : 'Pending sync',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                decoration: const InputDecoration(
                  labelText: 'Optional note',
                  hintText: 'e.g. Paid from salary day cash',
                  border: OutlineInputBorder(),
                ),
              ),
            ] else ...[
              const SizedBox(height: 6),
              Text(
                'Not ticked yet. Tap below to mark ₹$amount as saved today.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                if (tick != null) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _toggleAmount(amount);
                      },
                      child: const Text('Untick'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        service.updateNote(amount, noteController.text.trim());
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Save Note'),
                    ),
                  ),
                ] else
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _toggleAmount(amount);
                      },
                      icon: const Icon(Icons.check),
                      label: Text('Tick ₹$amount'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    noteController.dispose();
  }

  Future<void> _showReminderSheet() async {
    final reminder = Saving365ReminderService.instance;
    var enabled = reminder.isEnabled;
    var time = TimeOfDay(hour: reminder.hour, minute: reminder.minute);

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final formatted = time.format(ctx);
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.notifications_active_outlined, color: AppTheme.brandTeal),
                    const SizedBox(width: 8),
                    Text(
                      'Daily Saving Reminder',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Get a daily notification on your phone to tick today\'s box — works offline too.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enable daily reminder'),
                  subtitle: Text(enabled ? 'Every day at $formatted' : 'Turned off'),
                  value: enabled,
                  onChanged: (val) => setSheetState(() => enabled = val),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.access_time_outlined),
                  title: const Text('Reminder time'),
                  trailing: Text(
                    formatted,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.brandTeal,
                    ),
                  ),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: ctx,
                      initialTime: time,
                    );
                    if (picked != null) {
                      setSheetState(() => time = picked);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          await reminder.sendTestNotification(
                            title: 'Saving 365 — Test Reminder',
                            body: 'Notifications are working! Tap to tick today\'s box.',
                          );
                          if (!ctx.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Test notification sent!')),
                          );
                        },
                        child: const Text('Test Alert'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          if (enabled) {
                            final ok = await reminder.enableDaily(
                              hour: time.hour,
                              minute: time.minute,
                            );
                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? 'Daily reminder set for $formatted'
                                      : 'Notification permission denied in Android settings.',
                                ),
                              ),
                            );
                          } else {
                            await reminder.disable();
                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Daily reminder turned off.')),
                            );
                          }
                        },
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _formatSavedDate(String utcIso) {
    final dt = DateTime.tryParse(utcIso)?.toLocal();
    if (dt == null) return utcIso;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  int _columnsForWidth(double width) {
    if (width >= 900) return 10;
    if (width >= 600) return 7;
    if (width >= 360) return 5;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final service = Saving365Service.instance;
    final money = MoneyController.instance;
    final sync = SyncService.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Saving 365',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          ListenableBuilder(
            listenable: Saving365ReminderService.instance,
            builder: (context, _) {
              final enabled = Saving365ReminderService.instance.isEnabled;
              return IconButton(
                key: const Key('saving_365_reminder_btn'),
                tooltip: enabled
                    ? 'Daily reminder on (${Saving365ReminderService.instance.formattedTime})'
                    : 'Set daily reminder',
                onPressed: _showReminderSheet,
                icon: Icon(
                  enabled
                      ? Icons.notifications_active
                      : Icons.notifications_outlined,
                ),
              );
            },
          ),
          ListenableBuilder(
            listenable: Listenable.merge([sync, service]),
            builder: (context, _) {
              final pending = service.unsyncedTicks.length;
              return IconButton(
                tooltip: sync.isSyncing
                    ? 'Syncing...'
                    : pending > 0
                    ? '$pending pending sync — Tap to sync'
                    : 'Sync with Google Sheets',
                onPressed: sync.isSyncing ? null : _syncNow,
                icon: sync.isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Badge(
                        isLabelVisible: pending > 0,
                        label: Text('$pending'),
                        child: Icon(
                          pending > 0
                              ? Icons.cloud_upload_outlined
                              : Icons.cloud_done_outlined,
                        ),
                      ),
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([service, money]),
        builder: (context, _) {
          final summary = service.summary();
          final liveNet = money.summary.net;
          final effectiveBalance = service.balanceOverride ?? liveNet;
          final suggestion = Saving365Suggestion.compute(
            ticks: service.ticks,
            availableBalance: effectiveBalance,
            year: service.year,
            salaryDay: service.salaryDay,
          );
          final visibleAmounts = _visibleAmounts(service);

          return ListView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Saving365SummaryCard(summary: summary),
              const SizedBox(height: 12),
              SalaryDaySuggestionCard(
                suggestion: suggestion,
                salaryDay: service.salaryDay,
                isBalanceOverridden: service.balanceOverride != null,
                onTickSuggested: (amt) => _toggleAmount(amt),
                onTickAmount: (amt) => _toggleAmount(amt),
                onHighlightSuggested: _highlightAndScrollTo,
                onEditBalance: () => _editBalanceOverride(liveNet),
                onEditSalaryDay: _editSalaryDay,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() => _showMonthlyChart = !_showMonthlyChart);
                  },
                  icon: Icon(
                    _showMonthlyChart
                        ? Icons.expand_less
                        : Icons.bar_chart_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _showMonthlyChart
                        ? 'Hide Monthly Balance Chart'
                        : 'Show Monthly Balance Chart',
                  ),
                ),
              ),
              if (_showMonthlyChart) ...[
                MonthlySavingsBarChart(monthlyTotals: summary.monthlyTotals),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 4),
              Row(
                key: _gridSectionKey,
                children: [
                  Expanded(
                    child: Text(
                      'Challenge Chart (₹1 – ₹365)',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('saving_365_sort_toggle'),
                    onPressed: () {
                      setState(() {
                        _sort = _sort == Saving365Sort.ascending
                            ? Saving365Sort.descending
                            : Saving365Sort.ascending;
                      });
                    },
                    icon: const Icon(Icons.swap_vert, size: 18),
                    label: Text(
                      _sort == Saving365Sort.ascending
                          ? '₹1 → ₹365'
                          : '₹365 → ₹1',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChipItem(
                      label: 'All (365)',
                      selected: _filter == Saving365Filter.all,
                      onSelected: () =>
                          setState(() => _filter = Saving365Filter.all),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipItem(
                      label: 'Remaining (${summary.remainingCount})',
                      selected: _filter == Saving365Filter.remaining,
                      onSelected: () =>
                          setState(() => _filter = Saving365Filter.remaining),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipItem(
                      label: 'Saved (${summary.savedCount})',
                      selected: _filter == Saving365Filter.saved,
                      onSelected: () =>
                          setState(() => _filter = Saving365Filter.saved),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipItem(
                      label: '₹300+ (${summary.highTierRemainingCount} left)',
                      selected: _filter == Saving365Filter.highTier,
                      onSelected: () =>
                          setState(() => _filter = Saving365Filter.highTier),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _RangePill(
                      label: 'All',
                      selected: _rangeStart == null,
                      onTap: () => setState(() => _rangeStart = null),
                    ),
                    const SizedBox(width: 6),
                    _RangePill(
                      label: '₹1–100',
                      selected: _rangeStart == 1,
                      onTap: () => setState(() => _rangeStart = 1),
                    ),
                    const SizedBox(width: 6),
                    _RangePill(
                      label: '₹101–200',
                      selected: _rangeStart == 101,
                      onTap: () => setState(() => _rangeStart = 101),
                    ),
                    const SizedBox(width: 6),
                    _RangePill(
                      label: '₹201–300',
                      selected: _rangeStart == 201,
                      onTap: () => setState(() => _rangeStart = 201),
                    ),
                    const SizedBox(width: 6),
                    _RangePill(
                      label: '₹301–365',
                      selected: _rangeStart == 301,
                      onTap: () => setState(() => _rangeStart = 301),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (visibleAmounts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      'No boxes match this filter.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = _columnsForWidth(constraints.maxWidth);
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: visibleAmounts.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: 1.08,
                      ),
                      itemBuilder: (context, index) {
                        final amount = visibleAmounts[index];
                        final isTicked = service.isTicked(amount);
                        final isHighlighted = _highlightedAmount == amount;
                        final isSuggested =
                            suggestion.suggestedAmount == amount && !isTicked;
                        return _SavingAmountTile(
                          key: Key('saving_365_tile_$amount'),
                          amount: amount,
                          isTicked: isTicked,
                          isHighlighted: isHighlighted || isSuggested,
                          onTap: () => _toggleAmount(amount),
                          onLongPress: () => _showDetailSheet(amount),
                        );
                      },
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}

class _RangePill extends StatelessWidget {
  const _RangePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? AppTheme.brandTeal
        : AppTheme.brandTeal.withValues(alpha: 0.08);
    final fg = selected ? Colors.white : AppTheme.brandTeal;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          child: Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _SavingAmountTile extends StatelessWidget {
  const _SavingAmountTile({
    super.key,
    required this.amount,
    required this.isTicked,
    required this.isHighlighted,
    required this.onTap,
    required this.onLongPress,
  });

  final int amount;
  final bool isTicked;
  final bool isHighlighted;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  Color _tierColor() {
    if (amount >= 300) return AppTheme.expenseRed;
    if (amount >= 201) return const Color(0xFFD97706);
    if (amount >= 101) return const Color(0xFF0284C7);
    return AppTheme.brandTeal;
  }

  @override
  Widget build(BuildContext context) {
    final tier = _tierColor();
    final surface = Theme.of(context).colorScheme.surface;

    final bgColor = isTicked
        ? AppTheme.brandTeal
        : isHighlighted
        ? const Color(0xFFFEF3C7)
        : surface;
    final borderColor = isTicked
        ? AppTheme.brandTeal
        : isHighlighted
        ? const Color(0xFFD97706)
        : tier.withValues(alpha: 0.30);
    final textColor = isTicked
        ? Colors.white
        : isHighlighted
        ? const Color(0xFF92400E)
        : tier;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: isHighlighted ? 2.0 : 1.1,
            ),
          ),
          child: Stack(
            children: [
              if (amount >= 300 && !isTicked)
                Positioned(
                  top: 4,
                  right: 5,
                  child: Icon(
                    Icons.local_fire_department,
                    size: 11,
                    color: AppTheme.expenseRed.withValues(alpha: 0.75),
                  ),
                ),
              if (isTicked)
                const Positioned(
                  top: 4,
                  right: 5,
                  child: Icon(
                    Icons.check_circle,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '₹$amount',
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
