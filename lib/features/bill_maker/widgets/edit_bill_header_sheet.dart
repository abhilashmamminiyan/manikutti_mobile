import 'package:flutter/material.dart';

import '../../../core/models/bill_item.dart';
import '../../../core/services/bill_header_service.dart';
import '../../../core/theme/app_theme.dart';

/// Modal bottom sheet for editing the receipt header branding & footer text.
Future<BillHeaderConfig?> showEditBillHeaderSheet(
  BuildContext context, {
  required BillHeaderConfig current,
}) {
  return showModalBottomSheet<BillHeaderConfig>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _EditBillHeaderSheet(current: current),
  );
}

class _EditBillHeaderSheet extends StatefulWidget {
  const _EditBillHeaderSheet({required this.current});

  final BillHeaderConfig current;

  @override
  State<_EditBillHeaderSheet> createState() => _EditBillHeaderSheetState();
}

class _EditBillHeaderSheetState extends State<_EditBillHeaderSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _subtitleController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _footerController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.current.title);
    _subtitleController = TextEditingController(text: widget.current.subtitle);
    _phoneController = TextEditingController(text: widget.current.phone);
    _addressController = TextEditingController(text: widget.current.address);
    _footerController = TextEditingController(text: widget.current.footerNote);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subtitleController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _footerController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final updated = BillHeaderConfig(
      title: _titleController.text.trim().isEmpty
          ? BillHeaderConfig.defaultTitle
          : _titleController.text.trim(),
      subtitle: _subtitleController.text.trim(),
      phone: _phoneController.text.trim(),
      address: _addressController.text.trim(),
      footerNote: _footerController.text.trim().isEmpty
          ? BillHeaderConfig.defaultFooterNote
          : _footerController.text.trim(),
    );
    await BillHeaderService.instance.save(updated);
    if (!mounted) return;
    Navigator.of(context).pop(updated);
  }

  void _resetFields() {
    setState(() {
      _titleController.text = BillHeaderConfig.defaultTitle;
      _subtitleController.text = BillHeaderConfig.defaultSubtitle;
      _phoneController.text = '';
      _addressController.text = '';
      _footerController.text = BillHeaderConfig.defaultFooterNote;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Edit Receipt Header',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                TextButton(
                  onPressed: _resetFields,
                  child: const Text('Reset Default'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Header Title',
                hintText: 'MANIKUTTI',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.storefront_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _subtitleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Subtitle / Tagline (optional)',
                hintText: 'Grocery & Vegetable Receipt',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.short_text),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone Number (optional)',
                hintText: '+91 98765 43210',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _addressController,
              textCapitalization: TextCapitalization.words,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Address / Place (optional)',
                hintText: 'Town, District',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _footerController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Footer Message',
                hintText: 'Thank you!',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.favorite_border),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.brandTeal,
                padding: const EdgeInsets.symmetric(vertical: 14),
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
              label: const Text(
                'Save Header',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
