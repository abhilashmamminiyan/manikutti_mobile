/// Monthly recurring fixed expense template (pre-seeded to ₹13,868/month).
class FixedBill {
  const FixedBill({
    required this.id,
    required this.title,
    required this.defaultAmount,
    required this.category,
    required this.dueDay,
    this.isActive = true,
  });

  final String id;
  final String title;
  final double defaultAmount;
  final String category;
  final int dueDay;
  final bool isActive;

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'default_amount': defaultAmount,
    'category': category,
    'due_day': dueDay,
    'is_active': isActive ? 1 : 0,
  };

  static FixedBill fromMap(Map<String, Object?> map) {
    return FixedBill(
      id: map['id'] as String,
      title: map['title'] as String,
      defaultAmount: (map['default_amount'] as num).toDouble(),
      category: (map['category'] as String?) ?? 'Other',
      dueDay: (map['due_day'] as int?) ?? 1,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
    );
  }
}
