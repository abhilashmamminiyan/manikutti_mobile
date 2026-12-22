import 'package:flutter/material.dart';

import '../../core/constants/v1_defaults.dart';
import '../../core/models/daily_log_entry.dart';
import '../../core/models/transaction_entry.dart';
import '../../core/permissions/app_permissions.dart';
import '../../core/services/custom_options_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/type_selector_chips.dart';
import '../money/money_controller.dart';
import 'daily_log_controller.dart';

/// Full-screen Add / Edit form for 2027 daily activities, events & locations.
class AddEditDailyLogScreen extends StatefulWidget {
  const AddEditDailyLogScreen({super.key, this.existing, this.defaultDate});

  final DailyLogEntry? existing;
  final DateTime? defaultDate;

  @override
  State<AddEditDailyLogScreen> createState() => _AddEditDailyLogScreenState();
}

class _AddEditDailyLogScreenState extends State<AddEditDailyLogScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _noteController = TextEditingController();
  final _spendAmountController = TextEditingController();
  final _customEventTypeController = TextEditingController();
  final _customCategoryController = TextEditingController();

  late String _eventType;
  late DateTime _selectedDate;
  bool _addLinkedSpend = false;
  String _spendMode = 'Online';
  String _spendCategory = 'Travel & Petrol';
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _titleController.text = existing.activityTitle;
      _locationController.text = existing.location;
      _noteController.text = existing.note;
      _eventType = existing.eventType;
      _selectedDate = AppDateUtils.fromUtcIso(existing.dateUtc);
    } else {
      _eventType = 'Personal';
      _selectedDate = widget.defaultDate ?? DateTime.now();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _noteController.dispose();
    _spendAmountController.dispose();
    _customEventTypeController.dispose();
    _customCategoryController.dispose();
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

    String? linkedTxId = widget.existing?.linkedTransactionId;
    final dateUtc = AppDateUtils.toUtcIso(_selectedDate);
    final title = _titleController.text.trim();
    final location = _locationController.text.trim();

    final resolvedEventType = _eventType == 'Other'
        ? await CustomOptionsService.instance.addCustom(
            OptionGroup.eventType,
            _customEventTypeController.text,
          )
        : _eventType;

    try {
      if (!_isEditing && _addLinkedSpend) {
        final spend = double.tryParse(_spendAmountController.text.trim());
        if (spend != null && spend > 0) {
          final resolvedCategory = _spendCategory == 'Other'
              ? await CustomOptionsService.instance.addCustom(
                  OptionGroup.expenseCategory,
                  _customCategoryController.text,
                )
              : _spendCategory;
          linkedTxId = MoneyController.generateId();
          await MoneyController.instance.addTransaction(
            TransactionEntry(
              id: linkedTxId,
              dateUtc: dateUtc,
              type: 'expense',
              paymentMode: _spendMode,
              amount: spend,
              category: resolvedCategory,
              note: title,
              location: location,
              synced: 0,
            ),
          );
        }
      }

      final entry = DailyLogEntry(
        id: widget.existing?.id ?? DailyLogController.generateId(),
        dateUtc: dateUtc,
        activityTitle: title,
        eventType: resolvedEventType,
        location: location,
        note: _noteController.text.trim(),
        linkedTransactionId: linkedTxId,
        synced: 0,
      );

      if (_isEditing) {
        await DailyLogController.instance.updateLog(entry);
      } else {
        await DailyLogController.instance.addLog(entry);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save activity: $e')));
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
        title: const Text('Delete activity?'),
        content: Text('Remove "${existing.activityTitle}" from your diary?'),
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
      await DailyLogController.instance.deleteLog(existing.id);
      if (mounted) Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canLogMoney = PermissionService.instance.can(
      AppPermission.manageMoney,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Edit Activity' : 'Log Activity',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete activity',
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
            TextFormField(
              controller: _titleController,
              textCapitalization: TextCapitalization.sentences,
              autofocus: !_isEditing,
              decoration: InputDecoration(
                labelText: 'Activity / Event',
                hintText: 'e.g. Office shift, Visited GF, Movie night',
                prefixIcon: const Icon(Icons.event_note_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return 'Enter what you did or where you went';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Text(
              'Event Type',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            TypeSelectorChips(
              group: OptionGroup.eventType,
              selectedValue: _eventType,
              onChanged: (value) => setState(() => _eventType = value),
              customController: _customEventTypeController,
              customLabel: 'Custom event type',
              customHint: 'e.g. Study, Family, Sports',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _locationController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Location Visited',
                hintText: 'e.g. Kozhikode, Office, Home',
                prefixIcon: const Icon(Icons.location_on_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('Date'),
                subtitle: Text(AppDateUtils.formatDay(_selectedDate)),
                trailing: const Text('Change'),
                onTap: _pickDate,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Notes (optional)',
                hintText: 'Any memory or detail to remember later',
                prefixIcon: const Icon(Icons.notes_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            if (!_isEditing && canLogMoney) ...[
              const SizedBox(height: 16),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text(
                        'Add linked expense?',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Also logs this spending in your Money tab.',
                      ),
                      value: _addLinkedSpend,
                      onChanged: (value) =>
                          setState(() => _addLinkedSpend = value),
                    ),
                    if (_addLinkedSpend)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextFormField(
                              controller: _spendAmountController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Amount Spent (₹)',
                                prefixText: '₹ ',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (value) {
                                if (!_addLinkedSpend) return null;
                                final parsed = double.tryParse(
                                  (value ?? '').trim(),
                                );
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter an amount > 0';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              children: V1Defaults.paymentModes.map((mode) {
                                return ChoiceChip(
                                  label: Text(
                                    mode == 'Cash' ? 'Cash (Hand)' : 'Online',
                                  ),
                                  selected: _spendMode == mode,
                                  onSelected: (_) =>
                                      setState(() => _spendMode = mode),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Category',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            TypeSelectorChips(
                              group: OptionGroup.expenseCategory,
                              selectedValue: _spendCategory,
                              onChanged: (value) =>
                                  setState(() => _spendCategory = value),
                              customController: _customCategoryController,
                              customLabel: 'Custom category',
                              customHint: 'e.g. Coffee, Parking, Tickets',
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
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
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.brandTeal,
              ),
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
                _isEditing ? 'Update Activity' : 'Save Activity',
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
