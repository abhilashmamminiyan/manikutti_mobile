import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/bill_item.dart';
import '../../core/services/bill_header_service.dart';
import '../../core/services/bill_item_history_service.dart';
import '../../core/theme/app_theme.dart';
import 'bill_receipt_preview_screen.dart';
import 'widgets/edit_bill_header_sheet.dart';

/// Grocery & vegetable bill builder for creating and sharing Manikutti receipts.
///
/// The price entered for each item is the **total price for that quantity**
/// (not a per-kg / per-unit rate).
class BillMakerScreen extends StatefulWidget {
  const BillMakerScreen({super.key});

  @override
  State<BillMakerScreen> createState() => _BillMakerScreenState();
}

class _BillMakerScreenState extends State<BillMakerScreen> {
  final _nameController = TextEditingController();
  final _qtyController = TextEditingController(text: '1');
  final _priceController = TextEditingController();
  final _noteController = TextEditingController();
  final _nameFocusNode = FocusNode();

  final List<BillItem> _items = [];
  BillCategory _selectedCategory = BillCategory.vegetable;
  String _selectedUnit = 'pcs';
  String? _editingItemId;
  late DateTime _billDate;
  late String _billNumber;
  BillHeaderConfig _header = const BillHeaderConfig();

  int _nextId = 1;

  double get _grandTotal =>
      _items.fold<double>(0, (sum, item) => sum + item.totalPrice);

  @override
  void initState() {
    super.initState();
    _billDate = DateTime.now();
    _billNumber = BillDraft.generateBillNumber(_billDate);
    _header = BillHeaderService.instance.config;
    _nameController.addListener(_onNameChanged);
    _loadInitialData();
  }

  void _onNameChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadInitialData() async {
    final results = await Future.wait([
      BillHeaderService.instance.load(),
      BillItemHistoryService.instance.load(),
    ]);
    if (!mounted) return;
    setState(() {
      _header = results[0] as BillHeaderConfig;
    });
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _nameController.dispose();
    _qtyController.dispose();
    _priceController.dispose();
    _noteController.dispose();
    _nameFocusNode.dispose();
    super.dispose();
  }

  Future<void> _editHeader() async {
    final updated = await showEditBillHeaderSheet(context, current: _header);
    if (updated == null || !mounted) return;
    setState(() => _header = updated);
  }

  void _addOrUpdateItem() {
    final name = _nameController.text.trim();
    final qty = BillUnits.parseQuantity(_qtyController.text) ?? 0;
    final totalPrice = double.tryParse(_priceController.text.trim()) ?? -1;

    if (name.isEmpty) {
      _showToast('Enter a grocery or vegetable name.');
      _nameFocusNode.requestFocus();
      return;
    }
    if (qty <= 0) {
      _showToast('Enter a valid quantity (e.g. 1, 0.5, 1/2, 1/4, 3/4).');
      return;
    }
    if (totalPrice < 0) {
      _showToast('Enter a valid total price for this item.');
      return;
    }

    // Remember item name (supports Malayalam & English) for future bills.
    BillItemHistoryService.instance.remember(_selectedCategory, name);

    setState(() {
      if (_editingItemId != null) {
        final idx = _items.indexWhere((item) => item.id == _editingItemId);
        if (idx != -1) {
          _items[idx] = _items[idx].copyWith(
            name: name,
            quantity: qty,
            unit: _selectedUnit,
            totalPrice: totalPrice,
            category: _selectedCategory,
          );
        }
        _editingItemId = null;
      } else {
        _items.add(
          BillItem(
            id: 'item_${_nextId++}',
            name: name,
            quantity: qty,
            unit: _selectedUnit,
            totalPrice: totalPrice,
            category: _selectedCategory,
          ),
        );
      }

      _nameController.clear();
      _qtyController.text = '1';
      _priceController.clear();
    });
    _nameFocusNode.requestFocus();
  }

  void _startEditItem(BillItem item) {
    setState(() {
      _editingItemId = item.id;
      _selectedCategory = item.category;
      _nameController.text = item.name;
      final formatted = item.formattedQuantity;
      _qtyController.text = formatted.endsWith(' ${item.unit}')
          ? formatted.substring(0, formatted.length - item.unit.length - 1)
          : (item.quantity == item.quantity.roundToDouble()
                ? item.quantity.toStringAsFixed(0)
                : item.quantity.toString());
      _selectedUnit = BillUnits.all.contains(item.unit) ? item.unit : 'pcs';
      _priceController.text = item.totalPrice == item.totalPrice.roundToDouble()
          ? item.totalPrice.toStringAsFixed(0)
          : item.totalPrice.toStringAsFixed(2);
    });
    _nameFocusNode.requestFocus();
  }

  void _cancelEdit() {
    setState(() {
      _editingItemId = null;
      _nameController.clear();
      _qtyController.text = '1';
      _priceController.clear();
    });
  }

  void _removeItem(BillItem item) {
    final index = _items.indexOf(item);
    setState(() {
      if (_editingItemId == item.id) {
        _editingItemId = null;
        _nameController.clear();
        _qtyController.text = '1';
        _priceController.clear();
      }
      _items.remove(item);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed ${item.name}'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (!mounted) return;
            setState(() {
              final insertAt = index.clamp(0, _items.length);
              _items.insert(insertAt, item);
            });
          },
        ),
      ),
    );
  }

  Future<void> _confirmClearAll() async {
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all items?'),
        content: const Text(
          'This removes every item from the current bill draft.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.expenseRed),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (shouldClear != true || !mounted) return;
    setState(() {
      _items.clear();
      _editingItemId = null;
      _noteController.clear();
      _billDate = DateTime.now();
      _billNumber = BillDraft.generateBillNumber(_billDate);
    });
  }

  void _openPreview() {
    if (_items.isEmpty) {
      _showToast('Add at least one item to generate a receipt.');
      return;
    }
    FocusScope.of(context).unfocus();
    final draft = BillDraft(
      billNumber: _billNumber,
      dateLocal: _billDate,
      items: List<BillItem>.unmodifiable(_items),
      header: _header,
      customerNote: _noteController.text.trim(),
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BillReceiptPreviewScreen(initialDraft: draft),
      ),
    );
  }

  void _showToast(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Color _categoryColor(BillCategory category) {
    return switch (category) {
      BillCategory.vegetable => const Color(0xFF15803D),
      BillCategory.grocery => AppTheme.brandTeal,
      BillCategory.fruit => const Color(0xFFD97706),
      BillCategory.dairy => const Color(0xFF2563EB),
      BillCategory.other => const Color(0xFF6B7280),
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: BillItemHistoryService.instance,
      builder: (context, _) {
        final suggestionGroups = BillItemHistoryService.instance.suggestionsFor(
          _selectedCategory,
          query: _nameController.text,
        );
        final savedSuggestions = suggestionGroups.saved;
        final builtInSuggestions = suggestionGroups.builtIn;
        final totalChipCount =
            savedSuggestions.length + builtInSuggestions.length;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Bill Maker',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            actions: [
              if (_items.isNotEmpty)
                IconButton(
                  tooltip: 'Clear Bill',
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: _confirmClearAll,
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
            children: [
              // Editable Receipt Header Card
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  leading: ClipOval(
                    child: Image.asset(
                      'assets/icons/play_store_512.png',
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const CircleAvatar(
                            backgroundColor: AppTheme.brandTeal,
                            child: Icon(
                              Icons.receipt_long,
                              color: Colors.white,
                            ),
                          ),
                    ),
                  ),
                  title: Text(
                    _header.displayTitle,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    [
                      if (_header.displaySubtitle.isNotEmpty)
                        _header.displaySubtitle,
                      if (_header.phone.trim().isNotEmpty) _header.phone.trim(),
                    ].join(' • '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: TextButton.icon(
                    onPressed: _editHeader,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Add / Edit Item Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _editingItemId != null ? 'Edit Item' : 'Add Item',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (_editingItemId != null)
                            TextButton(
                              onPressed: _cancelEdit,
                              child: const Text('Cancel Edit'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final cat in BillCategory.values) ...[
                              ChoiceChip(
                                label: Text(cat.shortLabel),
                                selected: _selectedCategory == cat,
                                onSelected: (_) {
                                  setState(() => _selectedCategory = cat);
                                },
                              ),
                              const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('bill_item_name_field'),
                        controller: _nameController,
                        focusNode: _nameFocusNode,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Item Name (English / മലയാളം)',
                          hintText: 'e.g. Tomato, തക്കാളി, Rice',
                          border: OutlineInputBorder(),
                          isDense: true,
                          prefixIcon: Icon(Icons.shopping_basket_outlined),
                        ),
                      ),
                      if (totalChipCount > 0) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 40,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: totalChipCount,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 6),
                            itemBuilder: (context, index) {
                              if (index < savedSuggestions.length) {
                                final label = savedSuggestions[index];
                                return InputChip(
                                  avatar: const Icon(
                                    Icons.history,
                                    size: 15,
                                    color: AppTheme.brandTeal,
                                  ),
                                  label: Text(
                                    label,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: AppTheme.brandTeal
                                      .withValues(alpha: 0.08),
                                  onPressed: () {
                                    setState(() {
                                      _nameController.text = label;
                                      _nameController.selection =
                                          TextSelection.collapsed(
                                            offset: label.length,
                                          );
                                    });
                                  },
                                  onDeleted: () {
                                    BillItemHistoryService.instance.remove(
                                      _selectedCategory,
                                      label,
                                    );
                                  },
                                  deleteButtonTooltipMessage:
                                      'Remove saved item',
                                );
                              }
                              final label =
                                  builtInSuggestions[index -
                                      savedSuggestions.length];
                              return ActionChip(
                                label: Text(
                                  label,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  setState(() {
                                    _nameController.text = label;
                                    _nameController.selection =
                                        TextSelection.collapsed(
                                          offset: label.length,
                                        );
                                  });
                                },
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              key: const Key('bill_item_qty_field'),
                              controller: _qtyController,
                              keyboardType: TextInputType.text,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^[\d./ ]{0,8}$'),
                                ),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Qty / Count',
                                hintText: '1/2, 1/4',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('bill_item_unit_$_selectedUnit'),
                              initialValue: _selectedUnit,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Unit',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: [
                                for (final unit in BillUnits.all)
                                  DropdownMenuItem(
                                    value: unit,
                                    child: Text(unit),
                                  ),
                              ],
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() => _selectedUnit = value);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 4,
                            child: TextField(
                              key: const Key('bill_item_price_field'),
                              controller: _priceController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _addOrUpdateItem(),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d*\.?\d{0,2}'),
                                ),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Total ₹',
                                hintText: 'For qty',
                                prefixText: '₹ ',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_selectedUnit == 'kg' || _selectedUnit == 'L') ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Quick $_selectedUnit:',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            for (final option in BillUnits.quickKgOptions)
                              ActionChip(
                                key: Key('bill_quick_qty_${option.label}'),
                                label: Text(
                                  '${option.label} $_selectedUnit',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                visualDensity: VisualDensity.compact,
                                backgroundColor:
                                    (BillUnits.parseQuantity(
                                          _qtyController.text,
                                        ) ==
                                        option.value)
                                    ? AppTheme.brandTeal.withValues(alpha: 0.16)
                                    : null,
                                onPressed: () {
                                  setState(() {
                                    _qtyController.text = option.label;
                                  });
                                },
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        'Enter the total price for the entered quantity (not per kg / unit).',
                        style: textTheme.bodySmall?.copyWith(fontSize: 11),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        key: const Key('bill_add_item_button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.brandTeal,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: _addOrUpdateItem,
                        icon: Icon(
                          _editingItemId != null ? Icons.check : Icons.add,
                        ),
                        label: Text(
                          _editingItemId != null
                              ? 'Update Item'
                              : 'Add to Bill',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Added Items List
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Items (${_items.length})',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (_items.isNotEmpty)
                            Text(
                              BillDraft.formatAmount(_grandTotal),
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: AppTheme.brandTeal,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Column(
                            children: [
                              Icon(
                                Icons.receipt_long_outlined,
                                size: 36,
                                color: Theme.of(context).colorScheme.outline,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'No items added yet.\nAdd groceries or vegetables above to build your receipt.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        )
                      else
                        Column(
                          children: [
                            for (var i = 0; i < _items.length; i++) ...[
                              _AddedItemTile(
                                item: _items[i],
                                accentColor: _categoryColor(_items[i].category),
                                isEditing: _editingItemId == _items[i].id,
                                onEdit: () => _startEditItem(_items[i]),
                                onDelete: () => _removeItem(_items[i]),
                              ),
                              if (i < _items.length - 1)
                                const Divider(height: 1),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Optional receipt note
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: TextField(
                    controller: _noteController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Note on Receipt (optional)',
                      hintText: 'e.g. Paid by cash / Delivered',
                      border: OutlineInputBorder(),
                      isDense: true,
                      prefixIcon: Icon(Icons.note_outlined),
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_items.length} ${_items.length == 1 ? 'item' : 'items'} • Total',
                          style: textTheme.bodySmall,
                        ),
                        Text(
                          BillDraft.formatAmount(_grandTotal),
                          key: const Key('bill_grand_total_text'),
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: AppTheme.brandTeal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    key: const Key('bill_preview_button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.brandTeal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _items.isEmpty ? null : _openPreview,
                    icon: const Icon(Icons.receipt_long),
                    label: const Text(
                      'Preview Bill',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AddedItemTile extends StatelessWidget {
  const _AddedItemTile({
    required this.item,
    required this.accentColor,
    required this.isEditing,
    required this.onEdit,
    required this.onDelete,
  });

  final BillItem item;
  final Color accentColor;
  final bool isEditing;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isEditing
            ? AppTheme.brandTeal.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 36,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '${item.formattedQuantity} • ${item.category.shortLabel}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(
            BillDraft.formatAmount(item.totalPrice),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
          IconButton(
            tooltip: 'Edit item',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.edit_outlined, size: 19),
            onPressed: onEdit,
          ),
          IconButton(
            tooltip: 'Remove item',
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.delete_outline,
              size: 19,
              color: AppTheme.expenseRed,
            ),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
