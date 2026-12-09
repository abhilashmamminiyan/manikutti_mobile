import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/transaction_model.dart';

/// Service to manage confirmed bank balances and compute active account balances
class BankBalanceService {
  static final BankBalanceService instance = BankBalanceService._internal();
  BankBalanceService._internal();

  static const String _prefixBalance = 'bank_verified_balance_';
  static const String _prefixDate = 'bank_verified_date_';
  static const String keyDefaultBank = 'selected_bank_account';
  static const String keyCanaraDigits = 'bank_digits_canara';
  static const String keySbiDigits = 'bank_digits_sbi';

  final Map<String, double> _cachedBalances = {};
  final Map<String, DateTime> _cachedDates = {};
  String _defaultBank = TransactionModel.bankCanara;
  bool _initialized = false;

  /// Whether the service cache has been initialized from SharedPreferences
  bool get isInitialized => _initialized;

  /// Synchronous default bank getter (defaults to Canara Bank)
  String get defaultBankSync => _defaultBank;

  Future<String> getDefaultBank() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(keyDefaultBank);
      if (saved == TransactionModel.bankSbi ||
          saved == TransactionModel.bankCanara) {
        _defaultBank = saved!;
        return _defaultBank;
      }
      await prefs.setString(keyDefaultBank, TransactionModel.bankCanara);
      _defaultBank = TransactionModel.bankCanara;
    } catch (_) {}
    return _defaultBank;
  }

  Future<void> setDefaultBank(String bank) async {
    final normalized = bank.toLowerCase().contains('sbi')
        ? TransactionModel.bankSbi
        : TransactionModel.bankCanara;
    _defaultBank = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(keyDefaultBank, normalized);
    } catch (_) {}
  }

  Future<String> getBankDigits(String bank) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = bank == TransactionModel.bankSbi
          ? keySbiDigits
          : keyCanaraDigits;
      return prefs.getString(key) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> setBankDigits(String bank, String digits) async {
    final clean = digits.replaceAll(RegExp(r'[^0-9]'), '');
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = bank == TransactionModel.bankSbi
          ? keySbiDigits
          : keyCanaraDigits;
      await prefs.setString(key, clean);
    } catch (_) {}
  }

  /// Initialize in-memory cache from SharedPreferences
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedBank = prefs.getString(keyDefaultBank);
      if (savedBank == TransactionModel.bankSbi ||
          savedBank == TransactionModel.bankCanara) {
        _defaultBank = savedBank!;
      } else {
        _defaultBank = TransactionModel.bankCanara;
        await prefs.setString(keyDefaultBank, _defaultBank);
      }
      for (final bank in TransactionModel.supportedBanks) {
        final b = prefs.getDouble('$_prefixBalance$bank');
        if (b != null) _cachedBalances[bank] = b;

        final dStr = prefs.getString('$_prefixDate$bank');
        if (dStr != null && dStr.isNotEmpty) {
          final d = DateTime.tryParse(dStr)?.toLocal();
          if (d != null) _cachedDates[bank] = d;
        }
      }

      // Seed default verified baselines if not yet initialized
      if (!_cachedBalances.containsKey(TransactionModel.bankSbi)) {
        await setVerifiedBalance(
          TransactionModel.bankSbi,
          7017.00,
          DateTime(2026, 10, 15),
        );
      }
      if (!_cachedBalances.containsKey(TransactionModel.bankCanara)) {
        await setVerifiedBalance(
          TransactionModel.bankCanara,
          3516.92,
          DateTime(2026, 10, 15),
        );
      }

      // Absorb any newer balance detected from native bank SMS confirmations
      for (final bank in TransactionModel.supportedBanks) {
        final smsBalStr = prefs.getString('sms_latest_balance_$bank');
        final smsDateStr = prefs.getString('sms_latest_balance_date_$bank');
        if (smsBalStr != null && smsDateStr != null) {
          final smsBal = double.tryParse(smsBalStr);
          final smsDate = DateTime.tryParse(smsDateStr)?.toLocal();
          if (smsBal != null && smsDate != null) {
            final currentDate = _cachedDates[bank];
            if (currentDate == null || smsDate.isAfter(currentDate)) {
              await setVerifiedBalance(bank, smsBal, smsDate);
            }
            await prefs.remove('sms_latest_balance_$bank');
            await prefs.remove('sms_latest_balance_date_$bank');
          }
        }
      }
      _initialized = true;
    } catch (e) {
      debugPrint('[BankBalanceService] Error in init: $e');
    }
  }

  /// Get cached balance synchronously (available after init or set)
  double? getCachedBalance(String bank) => _cachedBalances[bank];

  /// Get cached date synchronously (available after init or set)
  DateTime? getCachedDate(String bank) => _cachedDates[bank];

  /// Save a verified balance (e.g. from an uploaded statement's closing balance or manual user adjustment)
  Future<void> setVerifiedBalance(
    String bank,
    double balance,
    DateTime asOfDate,
  ) async {
    _cachedBalances[bank] = balance;
    _cachedDates[bank] = asOfDate;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('$_prefixBalance$bank', balance);
      await prefs.setString(
        '$_prefixDate$bank',
        asOfDate.toUtc().toIso8601String(),
      );
      debugPrint(
        '[BankBalanceService] Set verified balance for $bank: ₹$balance as of $asOfDate',
      );
    } catch (e) {
      debugPrint('[BankBalanceService] Error saving verified balance: $e');
    }
  }

  /// Get the verified baseline balance for a given bank (if any)
  Future<double?> getVerifiedBalance(String bank) async {
    if (_cachedBalances.containsKey(bank)) return _cachedBalances[bank];
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getDouble('$_prefixBalance$bank');
      if (val != null) _cachedBalances[bank] = val;
      return val;
    } catch (e) {
      return null;
    }
  }

  /// Get the date of the verified baseline balance
  Future<DateTime?> getVerifiedDate(String bank) async {
    if (_cachedDates.containsKey(bank)) return _cachedDates[bank];
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('$_prefixDate$bank');
      if (str != null && str.isNotEmpty) {
        final dt = DateTime.tryParse(str)?.toLocal();
        if (dt != null) {
          _cachedDates[bank] = dt;
          return dt;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Clear verified balance for testing or reset
  Future<void> clearVerifiedBalance(String bank) async {
    _cachedBalances.remove(bank);
    _cachedDates.remove(bank);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefixBalance$bank');
      await prefs.remove('$_prefixDate$bank');
    } catch (_) {}
  }

  /// Compute the live, accurate balance of a bank account:
  /// - If a verified baseline balance exists as of [verifiedDate]:
  ///     Current Balance = verifiedBalance + sum(Credits after verifiedDate) - sum(Debits after verifiedDate)
  /// - If no verified baseline exists:
  ///     Current Balance = sum(All historical Credits for this bank) - sum(All historical Debits for this bank)
  double calculateBankBalance({
    required String bank,
    required List<TransactionModel> transactions,
    double? verifiedBalance,
    DateTime? verifiedDate,
  }) {
    // If not passed explicitly, use cached values
    final effectiveBal = verifiedBalance ?? _cachedBalances[bank];
    final effectiveDate = verifiedDate ?? _cachedDates[bank];

    if (effectiveBal != null && effectiveDate != null) {
      double running = effectiveBal;

      for (final t in transactions) {
        final tBank = (t.bankAccount != null && t.bankAccount!.isNotEmpty)
            ? t.bankAccount!
            : TransactionModel.bankSbi;
        if (tBank != bank) continue;

        final tDate = DateTime.tryParse(t.date)?.toLocal();
        if (tDate == null) continue;

        // Only count transactions logged AFTER the verified statement/anchor date
        if (tDate.isAfter(effectiveDate)) {
          if (t.type == TransactionModel.typeIncome) {
            running += t.amount;
          } else if (t.type == TransactionModel.typeExpense ||
              t.type == TransactionModel.typeFamily) {
            running -= t.amount;
          } else if (t.isTransfer) {
            if (t.category.toLowerCase().contains('income') ||
                t.note.toLowerCase().contains('received') ||
                t.note.toLowerCase().contains('from')) {
              running += t.amount;
            } else {
              running -= t.amount;
            }
          }
        }
      }
      return running;
    }

    // Fallback: all-time net
    double running = 0.0;
    for (final t in transactions) {
      final tBank = (t.bankAccount != null && t.bankAccount!.isNotEmpty)
          ? t.bankAccount!
          : TransactionModel.bankSbi;
      if (tBank != bank) continue;

      if (t.type == TransactionModel.typeIncome) {
        running += t.amount;
      } else if (t.type == TransactionModel.typeExpense ||
          t.type == TransactionModel.typeFamily) {
        running -= t.amount;
      } else if (t.isTransfer) {
        if (t.category.toLowerCase().contains('income') ||
            t.note.toLowerCase().contains('received') ||
            t.note.toLowerCase().contains('from')) {
          running += t.amount;
        } else {
          running -= t.amount;
        }
      }
    }
    return running;
  }
}
