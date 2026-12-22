import '../utils/date_utils.dart';

/// Single income or expense record stored offline in SQLite.
///
/// No running bank/wallet balance is tracked in v1 — records are summarized
/// strictly per calendar month, by category, and by payment mode (Cash/Online).
class TransactionEntry {
  const TransactionEntry({
    required this.id,
    required this.dateUtc,
    required this.type,
    required this.paymentMode,
    required this.amount,
    required this.category,
    this.incomeKind,
    this.note = '',
    this.location = '',
    this.fixedBillId,
    this.synced = 0,
  });

  /// Unique ID (client-generated so offline inserts sync cleanly in Day 7).
  final String id;

  /// Strictly UTC ISO-8601 timestamp ending in `Z`.
  final String dateUtc;

  /// `'income'` or `'expense'`.
  final String type;

  /// `'Salary'`, `'Monthly Bonus'`, `'Project Bonus'`, `'Other'` (for income).
  final String? incomeKind;

  /// `'Cash'` or `'Online'`.
  final String paymentMode;

  /// Positive amount in INR.
  final double amount;

  /// Expense category (e.g., `'Food'`, `'Home Loan'`, `'Recharge'`).
  final String category;

  /// Short description / memo.
  final String note;

  /// Optional location where money was spent or received.
  final String location;

  /// Optional link to a monthly fixed bill (`fixed_bills.id`).
  final String? fixedBillId;

  /// Offline sync flag: `0` = pending upload, `1` = synced to Google Sheet.
  final int synced;

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';
  bool get isCash => paymentMode == 'Cash';
  bool get isOnline => paymentMode == 'Online';
  bool get isSalary => isIncome && incomeKind == 'Salary';
  bool get isBonus =>
      isIncome &&
      (incomeKind == 'Monthly Bonus' || incomeKind == 'Project Bonus');

  DateTime get localDate => AppDateUtils.fromUtcIso(dateUtc);
  String get monthKey => AppDateUtils.monthKeyFromUtc(dateUtc);

  String get displayTitle {
    if (note.trim().isNotEmpty) return note.trim();
    if (isIncome) return incomeKind ?? 'Income';
    return category;
  }

  TransactionEntry copyWith({
    String? id,
    String? dateUtc,
    String? type,
    String? incomeKind,
    String? paymentMode,
    double? amount,
    String? category,
    String? note,
    String? location,
    String? fixedBillId,
    int? synced,
  }) {
    return TransactionEntry(
      id: id ?? this.id,
      dateUtc: dateUtc ?? this.dateUtc,
      type: type ?? this.type,
      incomeKind: incomeKind ?? this.incomeKind,
      paymentMode: paymentMode ?? this.paymentMode,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      note: note ?? this.note,
      location: location ?? this.location,
      fixedBillId: fixedBillId ?? this.fixedBillId,
      synced: synced ?? this.synced,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'date_utc': dateUtc,
    'type': type,
    'income_kind': incomeKind,
    'payment_mode': paymentMode,
    'amount': amount,
    'category': category,
    'note': note,
    'location': location,
    'fixed_bill_id': fixedBillId,
    'synced': synced,
  };

  static TransactionEntry fromMap(Map<String, Object?> map) {
    return TransactionEntry(
      id: map['id'] as String,
      dateUtc: map['date_utc'] as String,
      type: map['type'] as String,
      incomeKind: map['income_kind'] as String?,
      paymentMode: (map['payment_mode'] as String?) ?? 'Online',
      amount: (map['amount'] as num).toDouble(),
      category: (map['category'] as String?) ?? 'Other',
      note: (map['note'] as String?) ?? '',
      location: (map['location'] as String?) ?? '',
      fixedBillId: map['fixed_bill_id'] as String?,
      synced: (map['synced'] as int?) ?? 0,
    );
  }
}
