/// Pre-configured personal defaults for 2027 tracking.
///
/// Confirmed budget breakdown:
/// - Basic salary: ₹15,000 / month
/// - Fixed expenses: ₹13,868 / month
/// - Base buffer before bonuses: ₹1,132 / month
class FixedBillSeed {
  const FixedBillSeed({
    required this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.dueDay,
  });

  final String id;
  final String title;
  final double amount;
  final String category;
  final int dueDay;
}

class V1Defaults {
  static const double basicSalary = 15000;

  static const String trackerYearLabel = '2027 Personal Tracker';

  static const List<FixedBillSeed> fixedBills = [
    FixedBillSeed(
      id: 'fixed_home_loan',
      title: 'Home Loan',
      amount: 12500,
      category: 'Home Loan',
      dueDay: 5,
    ),
    FixedBillSeed(
      id: 'fixed_home_wifi',
      title: 'Home Wi-Fi',
      amount: 470,
      category: 'Bills & Wi-Fi',
      dueDay: 10,
    ),
    FixedBillSeed(
      id: 'fixed_my_recharge',
      title: 'My Mobile Recharge',
      amount: 349,
      category: 'Recharge',
      dueDay: 15,
    ),
    FixedBillSeed(
      id: 'fixed_her_recharge',
      title: 'Her Mobile Recharge',
      amount: 349,
      category: 'Recharge',
      dueDay: 15,
    ),
    FixedBillSeed(
      id: 'fixed_visit_petrol',
      title: 'Petrol (Visit Travel)',
      amount: 200,
      category: 'Travel & Petrol',
      dueDay: 20,
    ),
  ];

  static double get totalFixedMonthly =>
      fixedBills.fold<double>(0, (sum, item) => sum + item.amount);

  static double get monthlyBaseBuffer => basicSalary - totalFixedMonthly;

  static const List<String> expenseCategories = [
    'Home Loan',
    'Bills & Wi-Fi',
    'Recharge',
    'Travel & Petrol',
    'Food',
    'GF / Visit',
    'Shopping',
    'Health',
    'Fun & Outing',
    'Other',
  ];

  static const List<String> incomeKinds = [
    'Salary',
    'Monthly Bonus',
    'Project Bonus',
    'Previous Balance',
    'Other',
  ];

  static const List<String> paymentModes = ['Cash', 'Online'];

  static const List<String> eventTypes = [
    'Work',
    'Personal',
    'Travel',
    'Visit',
    'Outing',
    'Other',
  ];
}
