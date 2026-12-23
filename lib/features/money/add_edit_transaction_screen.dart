import 'package:flutter/material.dart';

import '../../core/constants/v1_defaults.dart';
import '../../core/models/transaction_entry.dart';
import '../../core/services/custom_options_service.dart';
import '../../core/services/salary_settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/type_selector_chips.dart';
import 'money_controller.dart';

/// Full-screen Add / Edit form for Income and Expense records.
class AddEditTransactionScreen extends StatefulWidget {
  const AddEditTransactionScreen({
    super.key,
    this.existing,
    this.initialType = 'expense',
    this.defaultDate,
  });

  final TransactionEntry? existing;
  final String initialType;
  final DateTime? defaultDate;

  @override
  State<AddEditTransactionScreen> createState() =>
      _AddEditTransactionScreenState();
}

class _AddEditTransactionScreenState extends State<AddEditTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _locationController = TextEditingController();
  final _customCategoryController = TextEditingController();
  final _customIncomeKindController = TextEditingController();

  late String _type;
  late String _paymentMode;
  late String _category;
  late String _incomeKind;
  late DateTime _selectedDate;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _type = existing.type;
      _paymentMode = existing.paymentMode;
      _category = existing.category;
      _incomeKind = existing.incomeKind ?? 'Salary';
      _selectedDate = existing.localDate;
      _amountController.text =
          existing.amount == existing.amount.roundToDouble()
          ? existing.amount.toStringAsFixed(0)
          : existing.amount.toStringAsFixed(2);
      _noteController.text = existing.note;
      _locationController.text = existing.location;
    } else {
      _type = widget.initialType;
      _paymentMode = 'Online';
      _category = 'Food';
      _incomeKind = 'Salary';
      _selectedDate = widget.defaultDate ?? DateTime.now();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _locationController.dispose();
    _customCategoryController.dispose();
    _customIncomeKindController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      _selectedDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDate.hour,
        _selectedDate.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    final amount = double.parse(_amountController.text.trim());
    final isIncome = _type == 'income';

    final resolvedIncomeKind = isIncome
        ? (_incomeKind == 'Other'
              ? await CustomOptionsService.instance.addCustom(
                  OptionGroup.incomeKind,
                  _customIncomeKindController.text,
                )
              : _incomeKind)
        : null;
    final resolvedCategory = isIncome
        ? (resolvedIncomeKind ?? 'Other')
        : (_category == 'Other'
              ? await CustomOptionsService.instance.addCustom(
                  OptionGroup.expenseCategory,
                  _customCategoryController.text,
                )
              : _category);

    final entry = TransactionEntry(
      id: widget.existing?.id ?? MoneyController.generateId(),
      dateUtc: AppDateUtils.toUtcIso(_selectedDate),
      type: _type,
      incomeKind: resolvedIncomeKind,
      paymentMode: _paymentMode,
      amount: amount,
      category: resolvedCategory,
      note: _noteController.text.trim(),
      location: _locationController.text.trim(),
      fixedBillId: widget.existing?.fixedBillId,
      synced: 0,
    );

    try {
      if (_isEditing) {
        await MoneyController.instance.updateTransaction(entry);
      } else {
        await MoneyController.instance.addTransaction(entry);
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to save: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final existing = widget.existing;
    if (existing == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete entry?'),
        content: Text(
          'Remove "${existing.displayTitle}" (${AppDateUtils.formatRupees(existing.amount)})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.expenseRed),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await MoneyController.instance.deleteTransaction(existing.id);
      if (mounted) Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isIncome = _type == 'income';
    final accentColor = isIncome ? AppTheme.incomeGreen : AppTheme.expenseRed;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing
              ? (isIncome ? 'Edit Income' : 'Edit Expense')
              : (isIncome ? 'Add Income' : 'Add Expense'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete entry',
              icon: const Icon(
                Icons.delete_outline,
                color: AppTheme.expenseRed,
              ),
              onPressed: _saving ? null : _confirmDelete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'expense',
                  label: Text('Expense'),
                  icon: Icon(Icons.arrow_upward),
                ),
                ButtonSegment(
                  value: 'income',
                  label: Text('Income'),
                  icon: Icon(Icons.arrow_downward),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (values) {
                setState(() => _type = values.first);
              },
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              autofocus: !_isEditing,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: accentColor,
              ),
              decoration: InputDecoration(
                labelText: 'Amount (₹)',
                prefixText: '₹ ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              validator: (value) {
                final parsed = double.tryParse((value ?? '').trim());
                if (parsed == null || parsed <= 0) {
                  return 'Enter an amount greater than 0';
                }
                return null;
              },
            ),
            if (isIncome) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: Text(
                      'Salary ${AppDateUtils.formatRupees(SalarySettingsService.instance.basicSalary)}',
                    ),
                    onPressed: () {
                      final salary = SalarySettingsService.instance.basicSalary;
                      setState(() {
                        _incomeKind = 'Salary';
                        _amountController.text =
                            salary == salary.roundToDouble()
                            ? salary.toStringAsFixed(0)
                            : salary.toStringAsFixed(2);
                        if (_noteController.text.isEmpty) {
                          _noteController.text = 'Monthly Basic Salary';
                        }
                      });
                    },
                  ),
                  ActionChip(
                    label: const Text('Bonus ₹5,000'),
                    onPressed: () {
                      setState(() {
                        _incomeKind = 'Monthly Bonus';
                        _amountController.text = '5000';
                      });
                    },
                  ),
                  ActionChip(
                    label: const Text('Bonus ₹10,000'),
                    onPressed: () {
                      setState(() {
                        _incomeKind = 'Project Bonus';
                        _amountController.text = '10000';
                      });
                    },
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Text(
              isIncome ? 'Received Via' : 'Payment Mode',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: V1Defaults.paymentModes.map((mode) {
                final isCash = mode == 'Cash';
                final selected = _paymentMode == mode;
                return ChoiceChip(
                  avatar: Icon(
                    isCash ? Icons.payments_outlined : Icons.qr_code_2_outlined,
                    size: 18,
                  ),
                  label: Text(isCash ? 'Cash (Hand)' : 'Online (UPI/Bank)'),
                  selected: selected,
                  onSelected: (_) => setState(() => _paymentMode = mode),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text(
              isIncome ? 'Income Type' : 'Category',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (isIncome)
              TypeSelectorChips(
                group: OptionGroup.incomeKind,
                selectedValue: _incomeKind,
                onChanged: (value) => setState(() => _incomeKind = value),
                customController: _customIncomeKindController,
                customLabel: 'Custom income type',
                customHint: 'e.g. Freelance, Refund, Gift',
              )
            else
              TypeSelectorChips(
                group: OptionGroup.expenseCategory,
                selectedValue: _category,
                onChanged: (value) => setState(() => _category = value),
                customController: _customCategoryController,
                customLabel: 'Custom category',
                customHint: 'e.g. Coffee, Bike Repair, Gifts',
              ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('Date'),
                subtitle: Text(AppDateUtils.formatDay(_selectedDate)),
                trailing: const Text('Change'),
                onTap: _pickDate,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: isIncome
                    ? 'Note (optional)'
                    : 'Note / What you bought',
                hintText: isIncome
                    ? 'e.g. Jan salary or project bonus'
                    : 'e.g. Lunch, bus ticket',
                prefixIcon: const Icon(Icons.notes_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _locationController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Location (optional)',
                hintText: 'e.g. Office, Home, Kozhikode',
                prefixIcon: const Icon(Icons.location_on_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            12 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SizedBox(
            height: 50,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: accentColor),
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check),
              label: Text(
                _isEditing
                    ? 'Update Entry'
                    : (isIncome ? 'Save Income' : 'Save Expense'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
