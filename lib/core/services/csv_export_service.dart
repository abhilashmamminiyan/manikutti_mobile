import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../db/app_database.dart';
import '../models/daily_log_entry.dart';
import '../models/fixed_bill.dart';
import '../models/transaction_entry.dart';
import '../utils/date_utils.dart';

/// Result returned after saving CSV files to device storage.
class CsvExportResult {
  const CsvExportResult({
    required this.directoryPath,
    required this.savedFiles,
    required this.transactionCount,
    required this.dailyLogCount,
    required this.fixedBillCount,
    required this.usedPublicDownloads,
  });

  final String directoryPath;
  final List<String> savedFiles;
  final int transactionCount;
  final int dailyLogCount;
  final int fixedBillCount;
  final bool usedPublicDownloads;
}

/// Builds Google Sheets-ready CSV exports from offline SQLite data.
class CsvExportService {
  CsvExportService._();

  static final CsvExportService instance = CsvExportService._();

  static final DateFormat _localCsvDate = DateFormat('yyyy-MM-dd HH:mm');
  static final DateFormat _fileStamp = DateFormat('yyyy-MM-dd_HHmm');

  /// Escapes a single CSV field following RFC-4180 rules.
  static String escapeField(Object? value) {
    final text = (value ?? '').toString();
    if (text.contains(',') ||
        text.contains('"') ||
        text.contains('\n') ||
        text.contains('\r')) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  static String _row(List<Object?> cells) => cells.map(escapeField).join(',');

  static String buildTransactionsCsv(List<TransactionEntry> items) {
    final lines = <String>[
      _row([
        'ID',
        'DateUTC',
        'DateLocal',
        'Type',
        'IncomeKind',
        'PaymentMode',
        'Amount',
        'Category',
        'Note',
        'Location',
        'FixedBillId',
        'Synced',
      ]),
      for (final tx in items)
        _row([
          tx.id,
          tx.dateUtc,
          _localCsvDate.format(tx.localDate),
          tx.type,
          tx.incomeKind ?? '',
          tx.paymentMode,
          tx.amount == tx.amount.roundToDouble()
              ? tx.amount.toStringAsFixed(0)
              : tx.amount.toStringAsFixed(2),
          tx.category,
          tx.note,
          tx.location,
          tx.fixedBillId ?? '',
          tx.synced,
        ]),
    ];
    return '${lines.join('\n')}\n';
  }

  static String buildDailyLogsCsv(List<DailyLogEntry> items) {
    final lines = <String>[
      _row([
        'ID',
        'DateUTC',
        'DateLocal',
        'ActivityTitle',
        'EventType',
        'Location',
        'Note',
        'LinkedTransactionId',
        'Synced',
      ]),
      for (final log in items)
        _row([
          log.id,
          log.dateUtc,
          _localCsvDate.format(AppDateUtils.fromUtcIso(log.dateUtc)),
          log.activityTitle,
          log.eventType,
          log.location,
          log.note,
          log.linkedTransactionId ?? '',
          log.synced,
        ]),
    ];
    return '${lines.join('\n')}\n';
  }

  static String buildFixedBillsCsv(List<FixedBill> items) {
    final lines = <String>[
      _row(['ID', 'Title', 'DefaultAmount', 'Category', 'DueDay', 'IsActive']),
      for (final bill in items)
        _row([
          bill.id,
          bill.title,
          bill.defaultAmount == bill.defaultAmount.roundToDouble()
              ? bill.defaultAmount.toStringAsFixed(0)
              : bill.defaultAmount.toStringAsFixed(2),
          bill.category,
          bill.dueDay,
          bill.isActive ? 1 : 0,
        ]),
    ];
    return '${lines.join('\n')}\n';
  }

  Future<String> loadTransactionsCsv({String? monthKey}) async {
    final items = monthKey == null
        ? await AppDatabase.instance.getAllTransactions()
        : await AppDatabase.instance.getTransactionsForMonth(monthKey);
    return buildTransactionsCsv(items);
  }

  Future<String> loadDailyLogsCsv({String? monthKey}) async {
    final items = monthKey == null
        ? await AppDatabase.instance.getAllDailyLogs()
        : await AppDatabase.instance.getDailyLogsForMonth(monthKey);
    return buildDailyLogsCsv(items);
  }

  /// Writes all 3 CSV files (`transactions`, `daily_logs`, `fixed_bills`).
  ///
  /// Attempts `/storage/emulated/0/Download/Manikutti` on Android first, and
  /// safely falls back to the app documents directory if restricted.
  Future<CsvExportResult> saveAllCsvFiles({String? monthKey}) async {
    final transactions = monthKey == null
        ? await AppDatabase.instance.getAllTransactions()
        : await AppDatabase.instance.getTransactionsForMonth(monthKey);
    final dailyLogs = monthKey == null
        ? await AppDatabase.instance.getAllDailyLogs()
        : await AppDatabase.instance.getDailyLogsForMonth(monthKey);
    final fixedBills = await AppDatabase.instance.getFixedBills();

    final stamp = _fileStamp.format(DateTime.now());
    final scope = monthKey ?? 'all';
    final target = await _resolveExportDirectory();

    final files = <String, String>{
      'manikutti_transactions_${scope}_$stamp.csv': buildTransactionsCsv(
        transactions,
      ),
      'manikutti_daily_logs_${scope}_$stamp.csv': buildDailyLogsCsv(dailyLogs),
      'manikutti_fixed_bills_$stamp.csv': buildFixedBillsCsv(fixedBills),
    };

    final writtenNames = <String>[];
    for (final entry in files.entries) {
      final file = File(p.join(target.directory.path, entry.key));
      await file.writeAsString(entry.value, flush: true);
      writtenNames.add(entry.key);
    }

    return CsvExportResult(
      directoryPath: target.directory.path,
      savedFiles: writtenNames,
      transactionCount: transactions.length,
      dailyLogCount: dailyLogs.length,
      fixedBillCount: fixedBills.length,
      usedPublicDownloads: target.isPublicDownloads,
    );
  }

  Future<({Directory directory, bool isPublicDownloads})>
  _resolveExportDirectory() async {
    if (Platform.isAndroid) {
      try {
        final publicDir = Directory('/storage/emulated/0/Download/Manikutti');
        if (!await publicDir.exists()) {
          await publicDir.create(recursive: true);
        }
        final probe = File(p.join(publicDir.path, '.write_check'));
        await probe.writeAsString('ok', flush: true);
        await probe.delete();
        return (directory: publicDir, isPublicDownloads: true);
      } catch (_) {
        // Scoped storage fallback below.
      }
      final external = await getExternalStorageDirectory();
      if (external != null) {
        final dir = Directory(p.join(external.path, 'exports'));
        if (!await dir.exists()) await dir.create(recursive: true);
        return (directory: dir, isPublicDownloads: false);
      }
    }

    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'exports'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return (directory: dir, isPublicDownloads: false);
  }
}
