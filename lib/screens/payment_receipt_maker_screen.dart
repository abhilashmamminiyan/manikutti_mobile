import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import '../database/db_helper.dart';
import '../models/transaction_model.dart';
import '../services/api_service.dart';
import '../services/bank_balance_service.dart';
import '../services/category_service.dart';
import '../services/screenshot_payee_rule_service.dart';
import '../services/sync_service.dart';
import '../services/widget_data_service.dart';
import '../theme/app_theme.dart';

class PaymentReceiptMakerScreen extends StatefulWidget {
  const PaymentReceiptMakerScreen({super.key});

  @override
  State<PaymentReceiptMakerScreen> createState() =>
      _PaymentReceiptMakerScreenState();
}

class _PaymentReceiptMakerScreenState extends State<PaymentReceiptMakerScreen> {
  static const MethodChannel _shareChannel = MethodChannel(
    'com.abhilash.manikutti/share',
  );

  final GlobalKey _receiptKey = GlobalKey();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  String _bankAccount = BankBalanceService.instance.defaultBankSync;
  String _category = 'Other';
  DateTime _selectedDateTime = DateTime.now();
  List<String> _categories = List<String>.from(
    CategoryService.defaultCategories,
  );
  List<ScreenshotPayeeRule> _payeeRules = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    final defaultBank = await BankBalanceService.instance.getDefaultBank();
    final cats = await CategoryService.instance.getExpenseCategories();
    final rules = await ScreenshotPayeeRuleService.instance.getRules();
    if (!mounted) return;
    setState(() {
      _bankAccount = defaultBank;
      _categories = <String>{
        ...cats,
        ...CategoryService.defaultCategories,
        'Home Loan',
        'EMI',
      }.toList();
      _payeeRules = rules;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<String?> _captureReceiptPng() async {
    final boundary =
        _receiptKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return null;

    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final pngBytes = byteData.buffer.asUint8List();
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/manikutti_receipt_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(pngBytes, flush: true);
    return file.path;
  }

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (!mounted) return;

    setState(() {
      _selectedDateTime = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _selectedDateTime.hour,
        pickedTime?.minute ?? _selectedDateTime.minute,
      );
    });
  }

  Future<void> _generateAndShare({required bool saveToLedger}) async {
    final payeeName = _nameController.text.trim();
    final amount = double.tryParse(_amountController.text.trim()) ?? 0.0;

    if (payeeName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Paid To / Name.')),
      );
      return;
    }
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      if (saveToLedger) {
        final email = await ApiService.instance.getUserEmail() ?? '';
        final familyCode = await ApiService.instance.getCachedFamilyCode();
        final note = _noteController.text.trim().isNotEmpty
            ? _noteController.text.trim()
            : 'Paid to $payeeName';
        final tx = TransactionModel(
          date: _selectedDateTime.toUtc().toIso8601String(),
          amount: amount,
          category: _category,
          note: note,
          isPaid: true,
          type: 'Expense',
          addedBy: email,
          familyCode: familyCode,
          synced: false,
          bankAccount: _bankAccount,
        );
        await DbHelper.instance.insertTransaction(tx);
        unawaited(WidgetDataService.updateWidgetData());
        unawaited(SyncService.instance.syncData());
      }

      await Future.delayed(const Duration(milliseconds: 50));
      final pngPath = await _captureReceiptPng();
      if (pngPath == null) {
        throw Exception('Could not render receipt image');
      }

      final amtDisplay = NumberFormat('#,##,##0.##', 'en_IN').format(amount);
      final caption =
          'Paid ₹$amtDisplay to $payeeName via $_bankAccount (${DateFormat('dd MMM yyyy, hh:mm a').format(_selectedDateTime)})';

      await _shareChannel.invokeMethod('shareImage', {
        'path': pngPath,
        'caption': caption,
        'whatsappOnly': true,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saveToLedger
                  ? 'Saved ₹$amtDisplay & opened share sheet!'
                  : 'Receipt ready to share!',
            ),
            backgroundColor: const Color(0xFF0F766E),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to create receipt: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final payeeDisplay = _nameController.text.trim().isEmpty
        ? 'Recipient Name'
        : _nameController.text.trim();
    final parsedAmt = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final amtDisplay = parsedAmt > 0
        ? NumberFormat('#,##,##0.##', 'en_IN').format(parsedAmt)
        : '0';

    return Scaffold(
      appBar: AppBar(title: const Text('Payment Receipt Maker')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Forgot to take a payment screenshot? Enter the name & amount to generate a shareable family receipt image.',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 16),

            if (_payeeRules.isNotEmpty) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _payeeRules.take(8).map((rule) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: const Icon(Icons.person_outline, size: 15),
                        label: Text(rule.label),
                        onPressed: () {
                          setState(() {
                            _nameController.text = rule.label;
                            if (_categories.contains(rule.category)) {
                              _category = rule.category;
                            }
                            if (rule.bankAccount != null &&
                                rule.bankAccount!.isNotEmpty) {
                              _bankAccount = rule.bankAccount!;
                            }
                            if (rule.customNote != null &&
                                rule.customNote!.isNotEmpty) {
                              _noteController.text = rule.customNote!;
                            }
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
            ],

            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Paid To (Name)',
                hintText: 'e.g. Nisha, KSEB, Medical Store',
                prefixIcon: const Icon(Icons.person_outline_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: 'Amount (₹)',
                prefixText: '₹ ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Bank Account Selector
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    avatar: const Icon(Icons.account_balance, size: 15),
                    label: const Text('Canara Bank'),
                    selected: _bankAccount == TransactionModel.bankCanara,
                    selectedColor: const Color(0xFF0284C7),
                    labelStyle: TextStyle(
                      color: _bankAccount == TransactionModel.bankCanara
                          ? Colors.white
                          : null,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                    onSelected: (v) {
                      if (v) {
                        setState(
                          () => _bankAccount = TransactionModel.bankCanara,
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    avatar: const Icon(Icons.account_balance, size: 15),
                    label: const Text('SBI'),
                    selected: _bankAccount == TransactionModel.bankSbi,
                    selectedColor: const Color(0xFF1E88E5),
                    labelStyle: TextStyle(
                      color: _bankAccount == TransactionModel.bankSbi
                          ? Colors.white
                          : null,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                    onSelected: (v) {
                      if (v) {
                        setState(() => _bankAccount = TransactionModel.bankSbi);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _categories.contains(_category)
                        ? _category
                        : _categories.first,
                    decoration: InputDecoration(
                      labelText: 'Category',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    items: _categories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: _pickDateTime,
                    borderRadius: BorderRadius.circular(14),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Date & Time',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        DateFormat('dd MMM, hh:mm a').format(_selectedDateTime),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _noteController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Note (Optional)',
                hintText: 'e.g. Monthly groceries or Home loan share',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 22),

            Text(
              'Shareable Receipt Preview',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),

            // Renderable Receipt Card
            RepaintBoundary(
              key: _receiptKey,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFF0F766E).withValues(alpha: 0.28),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: const BoxDecoration(
                        color: Color(0xFF059669),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '₹$amtDisplay',
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Paid to $payeeDisplay',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_noteController.text.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white10
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _noteController.text.trim(),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Divider(
                      color: isDark ? Colors.white12 : Colors.grey.shade200,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Paid via $_bankAccount',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          DateFormat(
                            'dd MMM yyyy • hh:mm a',
                          ).format(_selectedDateTime),
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? Colors.white70
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 14,
                          color: AppTheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Manikutti Family Payment Receipt',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _generateAndShare(saveToLedger: false),
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Share Image'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _generateAndShare(saveToLedger: true),
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                    label: const Text('Save & Share to WhatsApp'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F766E),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
