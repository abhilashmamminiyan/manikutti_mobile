import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/models/bill_item.dart';
import '../../../core/theme/app_theme.dart';

/// Crisp, always-light thermal receipt widget branded with the Manikutti logo.
///
/// Designed to look clean and legible both on screen and when exported as a
/// high-resolution PNG for WhatsApp sharing.
class ManikuttiReceiptCard extends StatelessWidget {
  const ManikuttiReceiptCard({super.key, required this.draft});

  final BillDraft draft;

  static const Color _paper = Color(0xFFFFFFFF);
  static const Color _ink = Color(0xFF182026);
  static const Color _mutedInk = Color(0xFF5C6B73);
  static const Color _divider = Color(0xFFCFD8DC);
  static const Color _brandTeal = AppTheme.brandTeal;
  static const Color _tealTint = Color(0xFFEAF4F5);

  @override
  Widget build(BuildContext context) {
    final header = draft.header;
    final formattedDate = DateFormat('d MMM yyyy').format(draft.dateLocal);
    final formattedTime = DateFormat('h:mm a').format(draft.dateLocal);
    final categoryTotals = draft.totalsByCategory;

    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      decoration: BoxDecoration(
        color: Colors.transparent,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: const BoxDecoration(
              color: _paper,
              borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
              border: Border(
                top: BorderSide(color: _brandTeal, width: 5),
                left: BorderSide(color: Color(0xFFE5ECEE), width: 1),
                right: BorderSide(color: Color(0xFFE5ECEE), width: 1),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Logo & editable header
                Center(
                  child: Container(
                    width: 78,
                    height: 78,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _brandTeal.withValues(alpha: 0.35),
                        width: 2,
                      ),
                      color: Colors.white,
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/icons/play_store_512.png',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const ColoredBox(
                              color: _tealTint,
                              child: Icon(
                                Icons.receipt_long,
                                color: _brandTeal,
                                size: 36,
                              ),
                            ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  header.displayTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _brandTeal,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                  ),
                ),
                if (header.displaySubtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    header.displaySubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _mutedInk,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (header.address.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    header.address.trim(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _mutedInk, fontSize: 11.5),
                  ),
                ],
                if (header.phone.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Ph: ${header.phone.trim()}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _mutedInk,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const _DashedDivider(color: _divider),
                const SizedBox(height: 10),
                // Bill meta strip
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'BILL NO',
                            style: TextStyle(
                              color: _mutedInk,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            draft.billNumber,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formattedDate,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          formattedTime,
                          style: const TextStyle(
                            color: _mutedInk,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const _DashedDivider(color: _divider),
                const SizedBox(height: 10),
                // Table header
                const Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        'ITEM',
                        style: TextStyle(
                          color: _mutedInk,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'QTY',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _mutedInk,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'AMOUNT',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: _mutedInk,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Divider(color: Color(0xFFE5ECEE), height: 1),
                const SizedBox(height: 6),
                // Line items
                for (var i = 0; i < draft.items.length; i++) ...[
                  _ReceiptLineRow(index: i + 1, item: draft.items[i]),
                  if (i < draft.items.length - 1) const SizedBox(height: 8),
                ],
                const SizedBox(height: 12),
                const _DashedDivider(color: _divider),
                const SizedBox(height: 10),
                // Item count & category breakdown
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Items',
                      style: TextStyle(
                        color: _mutedInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${draft.itemCount}',
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (categoryTotals.length > 1) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final entry in categoryTotals.entries)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F6F7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${entry.key.shortLabel}: ${BillDraft.formatAmount(entry.value)}',
                            style: const TextStyle(
                              color: _mutedInk,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                // Grand Total highlight box
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _tealTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _brandTeal.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'TOTAL AMOUNT',
                        style: TextStyle(
                          color: _brandTeal,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            BillDraft.formatAmount(draft.grandTotal),
                            style: const TextStyle(
                              color: _brandTeal,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (draft.customerNote.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFB),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Note: ${draft.customerNote.trim()}',
                      style: const TextStyle(
                        color: _mutedInk,
                        fontSize: 11.5,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const _DashedDivider(color: _divider),
                const SizedBox(height: 10),
                Text(
                  header.displayFooter,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Generated with Manikutti',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _mutedInk,
                    fontSize: 10,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
          // Subtle serrated receipt bottom edge
          CustomPaint(
            size: const Size(double.infinity, 10),
            painter: _ZigZagEdgePainter(
              fillColor: _paper,
              strokeColor: const Color(0xFFE5ECEE),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptLineRow extends StatelessWidget {
  const _ReceiptLineRow({required this.index, required this.item});

  final int index;
  final BillItem item;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$index. ${item.name}',
                style: const TextStyle(
                  color: ManikuttiReceiptCard._ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                item.category.shortLabel,
                style: const TextStyle(
                  color: ManikuttiReceiptCard._mutedInk,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            item.formattedQuantity,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ManikuttiReceiptCard._ink,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            BillDraft.formatAmount(item.totalPrice),
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: ManikuttiReceiptCard._ink,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const dashWidth = 5.0;
        const dashSpace = 4.0;
        final dashCount = (constraints.maxWidth / (dashWidth + dashSpace))
            .floor()
            .clamp(1, 200);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            dashCount,
            (_) => SizedBox(
              width: dashWidth,
              height: 1,
              child: DecoratedBox(decoration: BoxDecoration(color: color)),
            ),
          ),
        );
      },
    );
  }
}

class _ZigZagEdgePainter extends CustomPainter {
  const _ZigZagEdgePainter({
    required this.fillColor,
    required this.strokeColor,
  });

  final Color fillColor;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    const toothWidth = 12.0;
    final path = Path()..moveTo(0, 0);
    double x = 0;
    while (x < size.width) {
      final mid = (x + toothWidth / 2).clamp(0.0, size.width);
      final end = (x + toothWidth).clamp(0.0, size.width);
      path.lineTo(mid, size.height);
      path.lineTo(end, 0);
      x += toothWidth;
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  @override
  bool shouldRepaint(covariant _ZigZagEdgePainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.strokeColor != strokeColor;
}
