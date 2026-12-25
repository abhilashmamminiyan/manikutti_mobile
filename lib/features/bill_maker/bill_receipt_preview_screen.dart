import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/bill_item.dart';
import '../../core/services/bill_header_service.dart';
import '../../core/services/receipt_export_service.dart';
import '../../core/theme/app_theme.dart';
import 'widgets/edit_bill_header_sheet.dart';
import 'widgets/manikutti_receipt_card.dart';

/// Full-screen receipt preview with WhatsApp sharing, system share, and PNG save.
class BillReceiptPreviewScreen extends StatefulWidget {
  const BillReceiptPreviewScreen({super.key, required this.initialDraft});

  final BillDraft initialDraft;

  @override
  State<BillReceiptPreviewScreen> createState() =>
      _BillReceiptPreviewScreenState();
}

class _BillReceiptPreviewScreenState extends State<BillReceiptPreviewScreen> {
  final GlobalKey _receiptKey = GlobalKey();
  late BillDraft _draft;
  bool _busy = false;

  static const Color _whatsAppGreen = Color(0xFF16A34A);

  @override
  void initState() {
    super.initState();
    _draft = widget.initialDraft;
  }

  Future<void> _editHeader() async {
    final updated = await showEditBillHeaderSheet(
      context,
      current: _draft.header,
    );
    if (updated == null || !mounted) return;
    setState(() {
      _draft = BillDraft(
        billNumber: _draft.billNumber,
        dateLocal: _draft.dateLocal,
        items: _draft.items,
        header: updated,
        customerNote: _draft.customerNote,
      );
    });
  }

  Future<void> _share({required bool preferWhatsApp}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final pngBytes = await ReceiptExportService.instance.capturePng(
        _receiptKey,
      );
      final target = await ReceiptExportService.instance.sharePng(
        pngBytes: pngBytes,
        billNumber: _draft.billNumber,
        caption: _draft.buildShareCaption(),
        preferWhatsApp: preferWhatsApp,
      );
      if (!mounted) return;
      if (preferWhatsApp && target == 'chooser') {
        _showSnack('WhatsApp not found — opened share sheet instead.');
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      _showSnack(e.message ?? 'Could not share receipt.', isError: true);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Could not prepare receipt image: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveImage() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final pngBytes = await ReceiptExportService.instance.capturePng(
        _receiptKey,
      );
      final result = await ReceiptExportService.instance.savePng(
        pngBytes: pngBytes,
        billNumber: _draft.billNumber,
      );
      if (!mounted) return;
      _showSnack(
        result.usedPublicDownloads
            ? 'Receipt saved to Downloads/Manikutti'
            : 'Receipt saved to app receipts folder',
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack('Could not save receipt image: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.expenseRed : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: BillHeaderService.instance,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Receipt Preview',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            actions: [
              IconButton(
                tooltip: 'Edit Header',
                icon: const Icon(Icons.edit_note),
                onPressed: _editHeader,
              ),
            ],
          ),
          backgroundColor: isDark
              ? const Color(0xFF0F172A)
              : const Color(0xFFE8EEF0),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Center(
                child: RepaintBoundary(
                  key: _receiptKey,
                  child: Container(
                    color: Colors.transparent,
                    padding: const EdgeInsets.all(6),
                    child: ManikuttiReceiptCard(draft: _draft),
                  ),
                ),
              ),
            ),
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _whatsAppGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _busy
                        ? null
                        : () => _share(preferWhatsApp: true),
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.chat_bubble_outline),
                    label: const Text(
                      'Share on WhatsApp',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _share(preferWhatsApp: false),
                          icon: const Icon(Icons.share_outlined, size: 18),
                          label: const Text('More Share'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _saveImage,
                          icon: const Icon(Icons.download_outlined, size: 18),
                          label: const Text('Save Image'),
                        ),
                      ),
                    ],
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
