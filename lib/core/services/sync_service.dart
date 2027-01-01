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
import '../models/saving_365_models.dart';
import '../models/transaction_entry.dart';
import 'auth_service.dart';
import 'saving_365_service.dart';

class PendingDelete {
  const PendingDelete({required this.table, required this.id});

  final String table; // 'transactions' | 'fixedBills' | 'dailyLogs'
  final String id;

  Map<String, String> toJson() => {'table': table, 'id': id};

  static PendingDelete? fromJson(Map<String, dynamic> json) {
    final table = json['table']?.toString() ?? '';
    final id = json['id']?.toString() ?? '';
    if (table.isEmpty || id.isEmpty) return null;
    return PendingDelete(table: table, id: id);
  }

  String get key => '$table:$id';
}

class SyncResult {
  const SyncResult({
    required this.uploadedTransactions,
    required this.uploadedDailyLogs,
    required this.deletedRemoteCount,
    required this.totalTransactions,
    required this.totalDailyLogs,
    required this.totalFixedBills,
    required this.syncedAt,
  });

  final int uploadedTransactions;
  final int uploadedDailyLogs;
  final int deletedRemoteCount;
  final int totalTransactions;
  final int totalDailyLogs;
  final int totalFixedBills;
  final DateTime syncedAt;
}

/// Additive, offline-first sync engine for the 2027 tabs on the existing
/// Manikutti Personal Google Spreadsheet (`Transactions_2027`, `Fixed_Bills_2027`,
/// `Daily_Logs_2027`).
///
/// Deletes are queued offline in `SharedPreferences` and flushed via
/// `DELETE /api/sheets/v1-sync` so deleted rows never reappear on the next sync.
class SyncService extends ChangeNotifier {
  SyncService._();

  static final SyncService instance = SyncService._();

  static const String _lastSyncKey = 'v1_last_sync_utc';
  static const String _pendingDeletesKey = 'v1_pending_deletes';

  bool _syncing = false;
  DateTime? _lastSyncAt;
  String? _lastError;
  int _pendingCount = 0;
  List<PendingDelete> _pendingDeletes = const [];

  bool get isSyncing => _syncing;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastError => _lastError;
  int get pendingCount => _pendingCount;
  List<PendingDelete> get pendingDeletes => List.unmodifiable(_pendingDeletes);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastSyncKey);
    if (raw != null && raw.isNotEmpty) {
      _lastSyncAt = DateTime.tryParse(raw)?.toLocal();
    }
    _pendingDeletes = _loadPendingDeletesFromPrefs(prefs);
    notifyListeners();
  }

  List<PendingDelete> _loadPendingDeletesFromPrefs(SharedPreferences prefs) {
    final rawList = prefs.getStringList(_pendingDeletesKey) ?? const [];
    final parsed = <PendingDelete>[];
    for (final rawItem in rawList) {
      try {
        final decoded = jsonDecode(rawItem) as Map<String, dynamic>;
        final entry = PendingDelete.fromJson(decoded);
        if (entry != null) parsed.add(entry);
      } catch (_) {}
    }
    return parsed;
  }

  Future<void> _savePendingDeletes(List<PendingDelete> list) async {
    _pendingDeletes = list;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _pendingDeletesKey,
      list.map((e) => jsonEncode(e.toJson())).toList(),
    );
  }

  /// Queues a remote deletion so offline deletes never resurrect on next sync.
  Future<void> queueDelete(String table, String id) async {
    final key = '$table:$id';
    final next = List<PendingDelete>.from(_pendingDeletes);
    if (!next.any((item) => item.key == key)) {
      next.add(PendingDelete(table: table, id: id));
      await _savePendingDeletes(next);
      _pendingCount = _pendingCount + 1;
      notifyListeners();
    }
    triggerAutoSync();
  }

  Future<void> refreshPendingCount() async {
    final unsyncedTx = await AppDatabase.instance.getUnsyncedTransactions();
    final unsyncedLogs = await AppDatabase.instance.getUnsyncedDailyLogs();
    final unsyncedSaving365 = Saving365Service.instance.unsyncedTicks.length;
    _pendingCount =
        unsyncedTx.length +
        unsyncedLogs.length +
        unsyncedSaving365 +
        _pendingDeletes.length;
    notifyListeners();
  }

  /// Pure helper selecting remote transactions safe to insert/update locally
  /// without overwriting pending edits or resurrecting locally deleted rows.
  static List<TransactionEntry> selectRemoteTransactionsToMerge({
    required Set<String> pendingLocalIds,
    required List<TransactionEntry> remoteItems,
    Set<String> deletedLocalIds = const <String>{},
  }) {
    return remoteItems
        .where(
          (item) =>
              !pendingLocalIds.contains(item.id) &&
              !deletedLocalIds.contains(item.id),
        )
        .toList();
  }

  static List<DailyLogEntry> selectRemoteLogsToMerge({
    required Set<String> pendingLocalIds,
    required List<DailyLogEntry> remoteItems,
    Set<String> deletedLocalIds = const <String>{},
  }) {
    return remoteItems
        .where(
          (item) =>
              !pendingLocalIds.contains(item.id) &&
              !deletedLocalIds.contains(item.id),
        )
        .toList();
  }

  static List<FixedBill> selectRemoteBillsToMerge({
    required List<FixedBill> remoteItems,
    Set<String> deletedLocalIds = const <String>{},
  }) {
    return remoteItems
        .where((item) => !deletedLocalIds.contains(item.id))
        .toList();
  }

  /// Non-blocking auto-sync triggered after local SQLite writes/deletes.
  /// Silently skips if signed out, offline, or already syncing.
  void triggerAutoSync() {
    if (!AuthService.instance.isSignedIn || _syncing) return;
    syncNow().catchError(
      (_) => SyncResult(
        uploadedTransactions: 0,
        uploadedDailyLogs: 0,
        deletedRemoteCount: 0,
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

      // 1. Flush pending deletes FIRST so removed items stay deleted remotely.
      var deletedRemoteCount = 0;
      final remainingDeletes = <PendingDelete>[];
      for (final item in List<PendingDelete>.from(_pendingDeletes)) {
        try {
          final deleteResponse = await http.delete(
            Uri.parse('${AuthService.apiBaseUrl}/api/sheets/v1-sync'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(item.toJson()),
          );
          if (deleteResponse.statusCode == 401) {
            await AuthService.instance.signOut();
            throw Exception('Session expired. Please sign in again.');
          }
          if (deleteResponse.statusCode == 200) {
            deletedRemoteCount++;
          } else {
            remainingDeletes.add(item);
          }
        } catch (e) {
          if (e.toString().contains('Session expired')) rethrow;
          remainingDeletes.add(item);
        }
      }
      await _savePendingDeletes(remainingDeletes);

      final deletedTxIds = remainingDeletes
          .where((e) => e.table == 'transactions')
          .map((e) => e.id)
          .toSet();
      final deletedBillIds = remainingDeletes
          .where((e) => e.table == 'fixedBills')
          .map((e) => e.id)
          .toSet();
      final deletedLogIds = remainingDeletes
          .where((e) => e.table == 'dailyLogs')
          .map((e) => e.id)
          .toSet();
      final deletedSaving365Ids = remainingDeletes
          .where((e) => e.table == 'saving365')
          .map((e) => e.id)
          .toSet();

      // 2. Push unsynced local writes & pull latest remote rows.
      final unsyncedTx = (await db.getUnsyncedTransactions())
          .where((tx) => !deletedTxIds.contains(tx.id))
          .toList();
      final unsyncedLogs = (await db.getUnsyncedDailyLogs())
          .where((log) => !deletedLogIds.contains(log.id))
          .toList();
      final fixedBills = (await db.getFixedBills())
          .where((bill) => !deletedBillIds.contains(bill.id))
          .toList();
      final unsyncedSaving365 = Saving365Service.instance.unsyncedTicks
          .where((tick) => !deletedSaving365Ids.contains(tick.id))
          .toList();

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
        'saving365': unsyncedSaving365
            .map((tick) => tick.toApiPayload())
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

      final pushedTxIds = unsyncedTx.map((e) => e.id).toList();
      final pushedLogIds = unsyncedLogs.map((e) => e.id).toList();
      final pushedSaving365Ids = unsyncedSaving365.map((e) => e.id).toList();
      await db.markTransactionsSynced(pushedTxIds);
      await db.markDailyLogsSynced(pushedLogIds);
      await Saving365Service.instance.markSynced(pushedSaving365Ids);

      final remoteTx = ((body['transactions'] as List?) ?? const [])
          .map((raw) => _txFromApi(raw as Map<String, dynamic>))
          .toList();
      final remoteBills = ((body['fixedBills'] as List?) ?? const [])
          .map((raw) => _billFromApi(raw as Map<String, dynamic>))
          .toList();
      final remoteLogs = ((body['dailyLogs'] as List?) ?? const [])
          .map((raw) => _logFromApi(raw as Map<String, dynamic>))
          .toList();
      final remoteSaving365 = ((body['saving365'] as List?) ?? const [])
          .map(
            (raw) => Saving365Tick.fromJson(
              raw as Map<String, dynamic>,
              syncedOverride: true,
            ),
          )
          .whereType<Saving365Tick>()
          .toList();

      // Guard against mid-flight local writes and still-pending deletes.
      final stillPendingTxIds = (await db.getUnsyncedTransactions())
          .map((e) => e.id)
          .toSet();
      final stillPendingLogIds = (await db.getUnsyncedDailyLogs())
          .map((e) => e.id)
          .toSet();

      for (final tx in selectRemoteTransactionsToMerge(
        pendingLocalIds: stillPendingTxIds,
        remoteItems: remoteTx,
        deletedLocalIds: deletedTxIds,
      )) {
        await db.upsertRemoteTransaction(tx);
      }
      for (final bill in selectRemoteBillsToMerge(
        remoteItems: remoteBills,
        deletedLocalIds: deletedBillIds,
      )) {
        await db.upsertFixedBill(bill);
      }
      for (final log in selectRemoteLogsToMerge(
        pendingLocalIds: stillPendingLogIds,
        remoteItems: remoteLogs,
        deletedLocalIds: deletedLogIds,
      )) {
        await db.upsertRemoteDailyLog(log);
      }
      await Saving365Service.instance.mergeRemoteTicks(
        remoteSaving365,
        pendingDeleteIds: deletedSaving365Ids,
      );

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
        deletedRemoteCount: deletedRemoteCount,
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

  @visibleForTesting
  void resetPendingDeletesForTesting() {
    _pendingDeletes = const [];
    _pendingCount = 0;
    notifyListeners();
  }
}
