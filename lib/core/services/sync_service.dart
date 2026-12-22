import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/daily_log/daily_log_controller.dart';
import '../../features/fixed_bills/fixed_bills_controller.dart';
import '../../features/money/money_controller.dart';
import '../db/app_database.dart';
import '../models/daily_log_entry.dart';
import '../models/fixed_bill.dart';
import '../models/transaction_entry.dart';
import 'auth_service.dart';

class SyncResult {
  const SyncResult({
    required this.uploadedTransactions,
    required this.uploadedDailyLogs,
    required this.totalTransactions,
    required this.totalDailyLogs,
    required this.totalFixedBills,
    required this.syncedAt,
  });

  final int uploadedTransactions;
  final int uploadedDailyLogs;
  final int totalTransactions;
  final int totalDailyLogs;
  final int totalFixedBills;
  final DateTime syncedAt;
}

/// Additive, offline-first sync engine for the 2027 tabs on the existing
/// Manikutti Personal Google Spreadsheet (`Transactions_2027`, `Fixed_Bills_2027`,
/// `Daily_Logs_2027`). Never deletes local SQLite data.
class SyncService extends ChangeNotifier {
  SyncService._();

  static final SyncService instance = SyncService._();

  static const String _lastSyncKey = 'v1_last_sync_utc';

  bool _syncing = false;
  DateTime? _lastSyncAt;
  String? _lastError;
  int _pendingCount = 0;

  bool get isSyncing => _syncing;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastError => _lastError;
  int get pendingCount => _pendingCount;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastSyncKey);
    if (raw != null && raw.isNotEmpty) {
      _lastSyncAt = DateTime.tryParse(raw)?.toLocal();
    }
    notifyListeners();
  }

  Future<void> refreshPendingCount() async {
    final unsyncedTx = await AppDatabase.instance.getUnsyncedTransactions();
    final unsyncedLogs = await AppDatabase.instance.getUnsyncedDailyLogs();
    _pendingCount = unsyncedTx.length + unsyncedLogs.length;
    notifyListeners();
  }

  /// Pure helper selecting remote transactions safe to insert/update locally
  /// without overwriting any pending local (`synced == 0`) edits.
  static List<TransactionEntry> selectRemoteTransactionsToMerge({
    required Set<String> pendingLocalIds,
    required List<TransactionEntry> remoteItems,
  }) {
    return remoteItems
        .where((item) => !pendingLocalIds.contains(item.id))
        .toList();
  }

  static List<DailyLogEntry> selectRemoteLogsToMerge({
    required Set<String> pendingLocalIds,
    required List<DailyLogEntry> remoteItems,
  }) {
    return remoteItems
        .where((item) => !pendingLocalIds.contains(item.id))
        .toList();
  }

  /// Non-blocking auto-sync triggered after local SQLite writes.
  /// Silently skips if signed out, offline, or already syncing.
  void triggerAutoSync() {
    if (!AuthService.instance.isSignedIn || _syncing) return;
    syncNow().catchError(
      (_) => SyncResult(
        uploadedTransactions: 0,
        uploadedDailyLogs: 0,
        totalTransactions: 0,
        totalDailyLogs: 0,
        totalFixedBills: 0,
        syncedAt: DateTime.now(),
      ),
    );
  }

  Future<SyncResult> syncNow() async {
    final token = AuthService.instance.sessionToken;
    if (token == null || token.isEmpty) {
      throw Exception('Sign in with your email first to sync.');
    }

    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity.every((c) => c == ConnectivityResult.none)) {
      throw Exception('No internet connection. Local data is safe.');
    }

    _syncing = true;
    _lastError = null;
    notifyListeners();

    try {
      final db = AppDatabase.instance;
      final unsyncedTx = await db.getUnsyncedTransactions();
      final unsyncedLogs = await db.getUnsyncedDailyLogs();
      final fixedBills = await db.getFixedBills();

      final payload = {
        'transactions': unsyncedTx
            .map(
              (tx) => {
                'id': tx.id,
                'dateUtc': tx.dateUtc,
                'type': tx.type,
                'incomeKind': tx.incomeKind,
                'paymentMode': tx.paymentMode,
                'amount': tx.amount,
                'category': tx.category,
                'note': tx.note,
                'location': tx.location,
                'fixedBillId': tx.fixedBillId,
              },
            )
            .toList(),
        'fixedBills': fixedBills
            .map(
              (bill) => {
                'id': bill.id,
                'title': bill.title,
                'defaultAmount': bill.defaultAmount,
                'category': bill.category,
                'dueDay': bill.dueDay,
                'isActive': bill.isActive ? 1 : 0,
              },
            )
            .toList(),
        'dailyLogs': unsyncedLogs
            .map(
              (log) => {
                'id': log.id,
                'dateUtc': log.dateUtc,
                'activityTitle': log.activityTitle,
                'eventType': log.eventType,
                'location': log.location,
                'note': log.note,
                'linkedTransactionId': log.linkedTransactionId,
              },
            )
            .toList(),
      };

      final response = await http.post(
        Uri.parse('${AuthService.apiBaseUrl}/api/sheets/v1-sync'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(payload),
      );

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 401) {
        await AuthService.instance.signOut();
        throw Exception('Session expired. Please sign in again.');
      }
      if (response.statusCode != 200 || body['success'] != true) {
        throw Exception(body['error']?.toString() ?? 'Sync failed');
      }

      // Mark pushed rows synced locally.
      final pushedTxIds = unsyncedTx.map((e) => e.id).toList();
      final pushedLogIds = unsyncedLogs.map((e) => e.id).toList();
      await db.markTransactionsSynced(pushedTxIds);
      await db.markDailyLogsSynced(pushedLogIds);

      // Additive merge from server (never deletes local rows).
      final remoteTx = ((body['transactions'] as List?) ?? const [])
          .map((raw) => _txFromApi(raw as Map<String, dynamic>))
          .toList();
      final remoteBills = ((body['fixedBills'] as List?) ?? const [])
          .map((raw) => _billFromApi(raw as Map<String, dynamic>))
          .toList();
      final remoteLogs = ((body['dailyLogs'] as List?) ?? const [])
          .map((raw) => _logFromApi(raw as Map<String, dynamic>))
          .toList();

      // Guard against any local writes saved while the request was in flight.
      final stillPendingTxIds = (await db.getUnsyncedTransactions())
          .map((e) => e.id)
          .toSet();
      final stillPendingLogIds = (await db.getUnsyncedDailyLogs())
          .map((e) => e.id)
          .toSet();

      for (final tx in selectRemoteTransactionsToMerge(
        pendingLocalIds: stillPendingTxIds,
        remoteItems: remoteTx,
      )) {
        await db.upsertRemoteTransaction(tx);
      }
      for (final bill in remoteBills) {
        await db.upsertFixedBill(bill);
      }
      for (final log in selectRemoteLogsToMerge(
        pendingLocalIds: stillPendingLogIds,
        remoteItems: remoteLogs,
      )) {
        await db.upsertRemoteDailyLog(log);
      }

      final now = DateTime.now();
      _lastSyncAt = now;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastSyncKey, now.toUtc().toIso8601String());

      await Future.wait([
        MoneyController.instance.loadMonth(),
        FixedBillsController.instance.loadBills(),
        DailyLogController.instance.loadMonth(),
      ]);
      await refreshPendingCount();

      return SyncResult(
        uploadedTransactions: pushedTxIds.length,
        uploadedDailyLogs: pushedLogIds.length,
        totalTransactions: remoteTx.length,
        totalDailyLogs: remoteLogs.length,
        totalFixedBills: remoteBills.length,
        syncedAt: now,
      );
    } catch (e) {
      _lastError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  TransactionEntry _txFromApi(Map<String, dynamic> json) => TransactionEntry(
    id: json['id'].toString(),
    dateUtc: json['dateUtc'].toString(),
    type: json['type'].toString(),
    incomeKind: json['incomeKind']?.toString(),
    paymentMode: (json['paymentMode']?.toString()) ?? 'Online',
    amount: (json['amount'] as num).toDouble(),
    category: (json['category']?.toString()) ?? 'Other',
    note: (json['note']?.toString()) ?? '',
    location: (json['location']?.toString()) ?? '',
    fixedBillId: json['fixedBillId']?.toString(),
    synced: 1,
  );

  FixedBill _billFromApi(Map<String, dynamic> json) => FixedBill(
    id: json['id'].toString(),
    title: json['title'].toString(),
    defaultAmount: (json['defaultAmount'] as num).toDouble(),
    category: (json['category']?.toString()) ?? 'Other',
    dueDay: (json['dueDay'] as num).toInt(),
    isActive: json['isActive'] != 0 && json['isActive'] != false,
  );

  DailyLogEntry _logFromApi(Map<String, dynamic> json) => DailyLogEntry(
    id: json['id'].toString(),
    dateUtc: json['dateUtc'].toString(),
    activityTitle: json['activityTitle'].toString(),
    eventType: (json['eventType']?.toString()) ?? 'Personal',
    location: (json['location']?.toString()) ?? '',
    note: (json['note']?.toString()) ?? '',
    linkedTransactionId: json['linkedTransactionId']?.toString(),
    synced: 1,
  );
}
