import 'package:flutter/material.dart';

import '../../core/constants/v1_defaults.dart';
import '../../core/models/fixed_bill.dart';
import '../../core/models/transaction_entry.dart';
import '../../core/permissions/app_permissions.dart';
import '../../core/services/custom_options_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/type_selector_chips.dart';
import '../money/money_controller.dart';
import 'fixed_bills_controller.dart';

/// Monthly fixed commitments checklist (pre-seeded to ₹13,868).
class FixedBillsScreen extends StatelessWidget {
  const FixedBillsScreen({super.key});

  Future<void> _showPaySheet(BuildContext context, FixedBill bill) async {
    final amountController = TextEditingController(
      text: bill.defaultAmount == bill.defaultAmount.roundToDouble()
          ? bill.defaultAmount.toStringAsFixed(0)
          : bill.defaultAmount.toStringAsFixed(2),
    );
    var selectedMode = 'Online';
    final selectedMonth = MoneyController.instance.selectedMonth;
    final now = DateTime.now();
    final sameMonth =
        selectedMonth.year == now.year && selectedMonth.month == now.month;
    final payDate = sameMonth
        ? now
        : DateTime(
            selectedMonth.year,
            selectedMonth.month,
            bill.dueDay.clamp(
              1,
              DateTime(selectedMonth.year, selectedMonth.month + 1, 0).day,
            ),
          );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                20 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mark "${bill.title}" Paid',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Logs an expense in ${AppDateUtils.formatMonth(selectedMonth)} automatically.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Amount Paid (₹)',
                      prefixText: '₹ ',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: V1Defaults.paymentModes.map((mode) {
                      final isCash = mode == 'Cash';
                      return ChoiceChip(
                        avatar: Icon(
                          isCash
                              ? Icons.payments_outlined
                              : Icons.qr_code_2_outlined,
                          size: 16,
                        ),
                        label: Text(isCash ? 'Cash (Hand)' : 'Online'),
                        selected: selectedMode == mode,
                        onSelected: (_) =>
                            setSheetState(() => selectedMode = mode),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.incomeGreen,
                      ),
                      onPressed: () async {
                        final parsed = double.tryParse(
                          amountController.text.trim(),
                        );
                        if (parsed == null || parsed <= 0) return;
                        await FixedBillsController.instance.markBillPaid(
                          bill: bill,
                          paymentMode: selectedMode,
                          amount: parsed,
                          date: payDate,
                        );
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                      },
                      icon: const Icon(Icons.check),
                      label: const Text('Confirm Paid'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    amountController.dispose();
  }

  Future<void> _showUndoDialog(
    BuildContext context,
    FixedBill bill,
    TransactionEntry linkedTx,
  ) async {
    final undo = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${bill.title} is paid'),
        content: Text(
          'Paid ${AppDateUtils.formatRupees(linkedTx.amount)} via ${linkedTx.paymentMode} on ${AppDateUtils.formatDay(linkedTx.localDate)}.\n\nUndo payment and remove the logged expense?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep Paid'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.expenseRed),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Undo Payment'),
          ),
        ],
      ),
    );
    if (undo == true) {
      await FixedBillsController.instance.unmarkBillPaid(linkedTx);
    }
  }

  Future<void> _showBillForm(
    BuildContext context, {
    FixedBill? existing,
  }) async {
    final titleController = TextEditingController(text: existing?.title ?? '');
    final amountController = TextEditingController(
      text: existing == null
          ? ''
          : (existing.defaultAmount == existing.defaultAmount.roundToDouble()
                ? existing.defaultAmount.toStringAsFixed(0)
                : existing.defaultAmount.toStringAsFixed(2)),
    );
    final dueDayController = TextEditingController(
      text: (existing?.dueDay ?? 5).toString(),
    );
    final customCategoryController = TextEditingController();
    var category = existing?.category ?? 'Bills & Wi-Fi';
    final isEditing = existing != null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                20 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEditing ? 'Edit Fixed Bill' : 'Add Fixed Bill',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (isEditing)
                          IconButton(
                            tooltip: 'Delete bill',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppTheme.expenseRed,
                            ),
                            onPressed: () async {
                              await FixedBillsController.instance.deleteBill(
                                existing.id,
                              );
                              if (sheetContext.mounted) {
                                Navigator.of(sheetContext).pop();
                              }
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Bill Name',
                        hintText: 'e.g. Home Loan, Home Wi-Fi',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: amountController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Default Amount (₹)',
                              prefixText: '₹ ',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: dueDayController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Due Day',
                              hintText: '1-31',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Category',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TypeSelectorChips(
                      group: OptionGroup.expenseCategory,
                      selectedValue: category,
                      onChanged: (value) =>
                          setSheetState(() => category = value),
                      customController: customCategoryController,
                      customLabel: 'Custom category',
                      customHint: 'e.g. Subscription, Rent, Gym',
                      validateCustom: false,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.brandTeal,
                        ),
                        onPressed: () async {
                          final title = titleController.text.trim();
                          final amount = double.tryParse(
                            amountController.text.trim(),
                          );
                          final dueDay =
                              (int.tryParse(dueDayController.text.trim()) ?? 1)
                                  .clamp(1, 31);
                          if (title.isEmpty || amount == null || amount <= 0) {
                            return;
                          }
                          final resolvedCategory = category == 'Other'
                              ? await CustomOptionsService.instance.addCustom(
                                  OptionGroup.expenseCategory,
                                  customCategoryController.text,
                                )
                              : category;
                          await FixedBillsController.instance.saveBill(
                            FixedBill(
                              id:
                                  existing?.id ??
                                  FixedBillsController.generateId(),
                              title: title,
                              defaultAmount: amount,
                              category: resolvedCategory,
                              dueDay: dueDay,
                            ),
                          );
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                        },
                        child: Text(isEditing ? 'Update Bill' : 'Save Bill'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
    amountController.dispose();
    dueDayController.dispose();
    customCategoryController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final billsController = FixedBillsController.instance;
    final moneyController = MoneyController.instance;
    final canManage = PermissionService.instance.can(
      AppPermission.manageFixedBills,
    );
    final canLogMoney = PermissionService.instance.can(
      AppPermission.manageMoney,
    );

    return Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([billsController, moneyController]),
        builder: (context, _) {
          final bills = billsController.activeBills;
          final progress = FixedBillsProgress.compute(
            bills,
            moneyController.entries,
          );
          final textTheme = Theme.of(context).textTheme;

          return RefreshIndicator(
            onRefresh: () async {
              await billsController.loadBills();
              await moneyController.loadMonth();
            },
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
                          onPressed: moneyController.previousMonth,
                        ),
                        Text(
                          AppDateUtils.formatMonth(
                            moneyController.selectedMonth,
                          ),
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next month',
                          icon: const Icon(Icons.chevron_right),
                          onPressed: moneyController.nextMonth,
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
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Fixed Progress',
                                  style: textTheme.bodySmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${AppDateUtils.formatRupees(progress.totalPaid)} / ${AppDateUtils.formatRupees(progress.totalExpected)}',
                                  style: textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.brandTeal,
                                  ),
                                ),
                              ],
                            ),
                            Chip(
                              label: Text(
                                '${progress.paidCount} of ${progress.totalCount} paid',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: progress.ratio,
                            minHeight: 8,
                            backgroundColor: AppTheme.brandTeal.withValues(
                              alpha: 0.12,
                            ),
                            valueColor: AlwaysStoppedAnimation(
                              progress.paidCount == progress.totalCount &&
                                      progress.totalCount > 0
                                  ? AppTheme.incomeGreen
                                  : AppTheme.brandTeal,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          progress.remaining <= 0 && progress.totalCount > 0
                              ? 'All fixed bills paid for this month!'
                              : '${AppDateUtils.formatRupees(progress.remaining)} remaining',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (billsController.isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (bills.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No fixed bills added yet. Tap + Bill to add one.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  ...bills.map((bill) {
                    final paidTx = progress.paidTransactionByBillId[bill.id];
                    final isPaid = paidTx != null;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          onTap: canManage
                              ? () => _showBillForm(context, existing: bill)
                              : null,
                          leading: CircleAvatar(
                            backgroundColor: isPaid
                                ? AppTheme.incomeGreen.withValues(alpha: 0.14)
                                : AppTheme.brandTeal.withValues(alpha: 0.12),
                            child: isPaid
                                ? const Icon(
                                    Icons.check_circle,
                                    color: AppTheme.incomeGreen,
                                  )
                                : Text(
                                    '${bill.dueDay}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.brandTeal,
                                    ),
                                  ),
                          ),
                          title: Text(
                            bill.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              decoration: isPaid
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                            ),
                          ),
                          subtitle: Text(
                            isPaid
                                ? 'Paid ${AppDateUtils.formatRupees(paidTx.amount)} • ${paidTx.paymentMode}'
                                : '${bill.category} • Due day ${bill.dueDay} • ${AppDateUtils.formatRupees(bill.defaultAmount)}',
                          ),
                          trailing: isPaid
                              ? TextButton(
                                  onPressed: canLogMoney
                                      ? () => _showUndoDialog(
                                          context,
                                          bill,
                                          paidTx,
                                        )
                                      : null,
                                  child: const Text(
                                    'Paid',
                                    style: TextStyle(
                                      color: AppTheme.incomeGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                )
                              : FilledButton.tonal(
                                  onPressed: canLogMoney
                                      ? () => _showPaySheet(context, bill)
                                      : null,
                                  child: const Text('Pay'),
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
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              heroTag: 'fixed_add_fab',
              onPressed: () => _showBillForm(context),
              backgroundColor: AppTheme.brandTeal,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Bill'),
            )
          : null,
    );
  }
}
