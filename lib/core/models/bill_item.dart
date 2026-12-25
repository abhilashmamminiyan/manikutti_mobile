import 'dart:convert';

import 'package:intl/intl.dart';

/// Item category used to organize grocery & vegetable bills.
enum BillCategory {
  vegetable('Vegetable', 'Veg'),
  grocery('Grocery', 'Grocery'),
  fruit('Fruit', 'Fruit'),
  dairy('Dairy', 'Dairy'),
  other('Other', 'Other');

  const BillCategory(this.label, this.shortLabel);

  final String label;
  final String shortLabel;

  static BillCategory fromName(String? name) {
    for (final value in BillCategory.values) {
      if (value.name == name) return value;
    }
    return BillCategory.grocery;
  }
}

/// Supported units for quantity / count entries.
class BillUnits {
  static const List<String> all = [
    'pcs',
    'kg',
    'g',
    'L',
    'ml',
    'pack',
    'bunch',
    'bottle',
    'box',
    'dozen',
  ];

  /// Common quick-select quantities for `kg` entries.
  static const List<({String label, double value})> quickKgOptions = [
    (label: '1/4', value: 0.25),
    (label: '1/2', value: 0.5),
    (label: '3/4', value: 0.75),
    (label: '1', value: 1.0),
    (label: '1 1/2', value: 1.5),
    (label: '2', value: 2.0),
  ];

  /// Parses decimal (`0.5`, `1.25`), fraction (`1/2`, `1/4`, `3/4`), or mixed
  /// fraction (`1 1/2`) quantity strings. Returns `null` if invalid.
  static double? parseQuantity(String raw) {
    final text = raw.trim().replaceAll(',', '');
    if (text.isEmpty) return null;

    // Mixed fraction, e.g. "1 1/2"
    final mixedMatch = RegExp(r'^(\d+)\s+(\d+)\s*/\s*(\d+)$').firstMatch(text);
    if (mixedMatch != null) {
      final whole = double.tryParse(mixedMatch.group(1)!);
      final numPart = double.tryParse(mixedMatch.group(2)!);
      final denPart = double.tryParse(mixedMatch.group(3)!);
      if (whole != null && numPart != null && denPart != null && denPart != 0) {
        return whole + (numPart / denPart);
      }
      return null;
    }

    // Simple fraction, e.g. "1/2", "1/4", "3/4"
    final fracMatch = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(text);
    if (fracMatch != null) {
      final numPart = double.tryParse(fracMatch.group(1)!);
      final denPart = double.tryParse(fracMatch.group(2)!);
      if (numPart != null && denPart != null && denPart != 0) {
        return numPart / denPart;
      }
      return null;
    }

    return double.tryParse(text);
  }

  /// Formats a numeric quantity cleanly, displaying common `kg` / `L` quarters
  /// as `1/4`, `1/2`, `3/4` (e.g. `1/2 kg`, `1 1/4 kg`).
  static String formatQuantity(double quantity, String unit) {
    if (unit == 'kg' || unit == 'L') {
      final whole = quantity.floor();
      final frac = quantity - whole;
      String? fracText;
      if ((frac - 0.25).abs() < 0.001) {
        fracText = '1/4';
      } else if ((frac - 0.5).abs() < 0.001) {
        fracText = '1/2';
      } else if ((frac - 0.75).abs() < 0.001) {
        fracText = '3/4';
      }
      if (fracText != null) {
        final qtyText = whole > 0 ? '$whole $fracText' : fracText;
        return '$qtyText $unit';
      }
    }

    final qtyText = quantity == quantity.roundToDouble()
        ? quantity.toStringAsFixed(0)
        : quantity
              .toStringAsFixed(2)
              .replaceAll(RegExp(r'0+$'), '')
              .replaceAll(RegExp(r'\.$'), '');
    return '$qtyText $unit';
  }
}

/// Quick-pick suggestions for fast bill entry.
class BillQuickCatalog {
  static const Map<BillCategory, List<String>> suggestions = {
    BillCategory.vegetable: [
      'Onion',
      'Tomato',
      'Potato',
      'Carrot',
      'Beans',
      'Ladies Finger',
      'Cabbage',
      'Green Chilli',
      'Curry Leaves',
      'Ginger',
      'Garlic',
      'Brinjal',
      'Cucumber',
      'Drumstick',
      'Coriander',
    ],
    BillCategory.grocery: [
      'Rice',
      'Coconut Oil',
      'Sugar',
      'Salt',
      'Tea Powder',
      'Wheat Flour',
      'Dal',
      'Chilli Powder',
      'Turmeric',
      'Mustard',
      'Soap',
      'Dishwash',
      'Biscuit',
    ],
    BillCategory.fruit: [
      'Banana',
      'Apple',
      'Orange',
      'Grapes',
      'Mango',
      'Watermelon',
      'Lemon',
      'Papaya',
    ],
    BillCategory.dairy: ['Milk', 'Curd', 'Egg', 'Paneer', 'Butter', 'Ghee'],
    BillCategory.other: ['Bread', 'Water', 'Snacks', 'Flowers'],
  };
}

/// Editable receipt header & branding details.
class BillHeaderConfig {
  const BillHeaderConfig({
    this.title = defaultTitle,
    this.subtitle = defaultSubtitle,
    this.phone = '',
    this.address = '',
    this.footerNote = defaultFooterNote,
  });

  static const String defaultTitle = 'MANIKUTTI';
  static const String defaultSubtitle = 'Grocery & Vegetable Receipt';
  static const String defaultFooterNote = 'Thank you!';

  final String title;
  final String subtitle;
  final String phone;
  final String address;
  final String footerNote;

  String get displayTitle => title.trim().isEmpty ? defaultTitle : title.trim();

  String get displaySubtitle => subtitle.trim();

  String get displayFooter =>
      footerNote.trim().isEmpty ? defaultFooterNote : footerNote.trim();

  BillHeaderConfig copyWith({
    String? title,
    String? subtitle,
    String? phone,
    String? address,
    String? footerNote,
  }) {
    return BillHeaderConfig(
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      footerNote: footerNote ?? this.footerNote,
    );
  }

  Map<String, Object?> toJson() => {
    'title': title,
    'subtitle': subtitle,
    'phone': phone,
    'address': address,
    'footerNote': footerNote,
  };

  String toJsonString() => jsonEncode(toJson());

  static BillHeaderConfig fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const BillHeaderConfig();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return BillHeaderConfig(
        title: (map['title'] as String?) ?? defaultTitle,
        subtitle: (map['subtitle'] as String?) ?? defaultSubtitle,
        phone: (map['phone'] as String?) ?? '',
        address: (map['address'] as String?) ?? '',
        footerNote: (map['footerNote'] as String?) ?? defaultFooterNote,
      );
    } catch (_) {
      return const BillHeaderConfig();
    }
  }
}

/// Single bill line item where [totalPrice] is the TOTAL for [quantity] [unit].
class BillItem {
  const BillItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.totalPrice,
    this.category = BillCategory.vegetable,
  });

  final String id;
  final String name;
  final double quantity;
  final String unit;

  /// Total price in INR for this line item's [quantity] (not per-unit rate).
  final double totalPrice;
  final BillCategory category;

  String get formattedQuantity => BillUnits.formatQuantity(quantity, unit);

  BillItem copyWith({
    String? id,
    String? name,
    double? quantity,
    String? unit,
    double? totalPrice,
    BillCategory? category,
  }) {
    return BillItem(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      totalPrice: totalPrice ?? this.totalPrice,
      category: category ?? this.category,
    );
  }
}

/// In-memory bill draft rendered onto the shareable Manikutti receipt.
class BillDraft {
  const BillDraft({
    required this.billNumber,
    required this.dateLocal,
    required this.items,
    required this.header,
    this.customerNote = '',
  });

  final String billNumber;
  final DateTime dateLocal;
  final List<BillItem> items;
  final BillHeaderConfig header;
  final String customerNote;

  int get itemCount => items.length;

  double get grandTotal =>
      items.fold<double>(0, (sum, item) => sum + item.totalPrice);

  /// Breakdown totals by category (only non-zero entries).
  Map<BillCategory, double> get totalsByCategory {
    final map = <BillCategory, double>{};
    for (final item in items) {
      map[item.category] = (map[item.category] ?? 0) + item.totalPrice;
    }
    return map;
  }

  /// Generates a clean receipt number such as `MK-20261225-1107`.
  static String generateBillNumber(DateTime now) {
    final local = now.toLocal();
    return 'MK-${DateFormat('yyyyMMdd-HHmm').format(local)}';
  }

  /// Formats INR prices showing paise only when non-zero (e.g. `₹120` or `₹45.50`).
  static String formatAmount(num value) {
    final hasDecimals = (value - value.roundToDouble()).abs() > 0.004;
    final fmt = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: hasDecimals ? 2 : 0,
    );
    return fmt.format(value);
  }

  /// Short plain-text caption sent along with the WhatsApp receipt image.
  String buildShareCaption() {
    final dateText = DateFormat('d MMM yyyy, h:mm a').format(dateLocal);
    return '${header.displayTitle} Bill ($billNumber)\n'
        '$dateText • $itemCount ${itemCount == 1 ? 'item' : 'items'}\n'
        'Total: ${formatAmount(grandTotal)}';
  }
}
