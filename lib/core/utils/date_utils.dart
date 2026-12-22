import 'package:intl/intl.dart';

/// Shared date and currency helpers for Manikutti v1.
///
/// Architectural contract:
/// All timestamps persisted to SQLite or synced to Google Sheets MUST be stored
/// in UTC ISO-8601 format (`.toUtc().toIso8601String()`).
class AppDateUtils {
  static final NumberFormat _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static String toUtcIso(DateTime date) => date.toUtc().toIso8601String();

  static DateTime fromUtcIso(String utcIso) => DateTime.parse(utcIso).toLocal();

  /// Returns a month key like `2027-01` using the date in local timezone.
  static String monthKey(DateTime date) {
    final local = date.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}';
  }

  static String monthKeyFromUtc(String utcIso) => monthKey(fromUtcIso(utcIso));

  static String formatMonth(DateTime date) =>
      DateFormat('MMMM yyyy').format(date.toLocal());

  static String formatDay(DateTime date) =>
      DateFormat('EEE, d MMM yyyy').format(date.toLocal());

  static String formatRupees(num amount) => _inrFormat.format(amount);
}
