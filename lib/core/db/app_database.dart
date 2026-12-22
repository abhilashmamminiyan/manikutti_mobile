import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../constants/v1_defaults.dart';
import '../models/daily_log_entry.dart';
import '../models/fixed_bill.dart';
import '../models/transaction_entry.dart';
import '../utils/date_utils.dart';

/// Offline-first SQLite database for Manikutti v1.
///
/// Tables:
/// - `transactions` : Income (Salary/Bonus/Other) & Expenses (Cash/Online)
/// - `fixed_bills`  : Monthly fixed templates (pre-seeded to ₹13,868)
/// - `daily_logs`   : 2027 daily activities, events & locations visited
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const String dbName = 'manikutti_v1.db';
  static const int dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;
    return init();
  }

  Future<Database> init() async {
    final existing = _db;
    if (existing != null) return existing;

    final dir = await getDatabasesPath();
    final path = p.join(dir, dbName);

    final db = await openDatabase(
      path,
      version: dbVersion,
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE transactions (
            id TEXT PRIMARY KEY,
            date_utc TEXT NOT NULL,
            type TEXT NOT NULL,
            income_kind TEXT,
            payment_mode TEXT NOT NULL,
            amount REAL NOT NULL,
            category TEXT NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            location TEXT NOT NULL DEFAULT '',
            fixed_bill_id TEXT,
            synced INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await database.execute('''
          CREATE TABLE fixed_bills (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            default_amount REAL NOT NULL,
            category TEXT NOT NULL,
            due_day INTEGER NOT NULL,
            is_active INTEGER NOT NULL DEFAULT 1
          )
        ''');

        await database.execute('''
          CREATE TABLE daily_logs (
            id TEXT PRIMARY KEY,
            date_utc TEXT NOT NULL,
            activity_title TEXT NOT NULL,
            event_type TEXT NOT NULL,
            location TEXT NOT NULL DEFAULT '',
            note TEXT NOT NULL DEFAULT '',
            linked_transaction_id TEXT,
            synced INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await _seedFixedBills(database);
      },
    );

    _db = db;
    return db;
  }

  Future<void> _seedFixedBills(Database db) async {
    for (final seed in V1Defaults.fixedBills) {
      await db.insert(
        'fixed_bills',
        FixedBill(
          id: seed.id,
          title: seed.title,
          defaultAmount: seed.amount,
          category: seed.category,
          dueDay: seed.dueDay,
        ).toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<List<TransactionEntry>> getAllTransactions() async {
    final db = await database;
    final rows = await db.query('transactions', orderBy: 'date_utc DESC');
    return rows.map(TransactionEntry.fromMap).toList();
  }

  /// Fetches transactions matching a local calendar [monthKey] like `2027-01`.
  ///
  /// Filtering in Dart using `AppDateUtils.monthKeyFromUtc` guarantees accurate
  /// month boundaries in IST even for entries saved near midnight UTC.
  Future<List<TransactionEntry>> getTransactionsForMonth(
    String monthKey,
  ) async {
    final all = await getAllTransactions();
    return all.where((entry) => entry.monthKey == monthKey).toList();
  }

  Future<void> insertTransaction(TransactionEntry entry) async {
    final db = await database;
    final normalized = entry.copyWith(
      dateUtc: _ensureUtcIso(entry.dateUtc),
      synced: 0,
    );
    await db.insert(
      'transactions',
      normalized.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateTransaction(TransactionEntry entry) async {
    final db = await database;
    final normalized = entry.copyWith(
      dateUtc: _ensureUtcIso(entry.dateUtc),
      synced: 0,
    );
    await db.update(
      'transactions',
      normalized.toMap(),
      where: 'id = ?',
      whereArgs: [normalized.id],
    );
  }

  Future<void> deleteTransaction(String id) async {
    final db = await database;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<TransactionEntry>> getUnsyncedTransactions() async {
    final db = await database;
    final rows = await db.query(
      'transactions',
      where: 'synced = 0',
      orderBy: 'date_utc ASC',
    );
    return rows.map(TransactionEntry.fromMap).toList();
  }

  Future<void> markTransactionsSynced(List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final id in ids) {
      batch.update(
        'transactions',
        {'synced': 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> upsertRemoteTransaction(TransactionEntry entry) async {
    final db = await database;
    final normalized = entry.copyWith(
      dateUtc: _ensureUtcIso(entry.dateUtc),
      synced: 1,
    );
    await db.insert(
      'transactions',
      normalized.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<FixedBill>> getFixedBills() async {
    final db = await database;
    final rows = await db.query(
      'fixed_bills',
      orderBy: 'due_day ASC, title ASC',
    );
    return rows.map(FixedBill.fromMap).toList();
  }

  Future<void> upsertFixedBill(FixedBill bill) async {
    final db = await database;
    await db.insert(
      'fixed_bills',
      bill.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteFixedBill(String id) async {
    final db = await database;
    await db.delete('fixed_bills', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<DailyLogEntry>> getAllDailyLogs() async {
    final db = await database;
    final rows = await db.query('daily_logs', orderBy: 'date_utc DESC');
    return rows.map(DailyLogEntry.fromMap).toList();
  }

  Future<List<DailyLogEntry>> getDailyLogsForMonth(String monthKey) async {
    final all = await getAllDailyLogs();
    return all
        .where(
          (entry) => AppDateUtils.monthKeyFromUtc(entry.dateUtc) == monthKey,
        )
        .toList();
  }

  Future<void> insertDailyLog(DailyLogEntry entry) async {
    final db = await database;
    final normalized = DailyLogEntry(
      id: entry.id,
      dateUtc: _ensureUtcIso(entry.dateUtc),
      activityTitle: entry.activityTitle,
      eventType: entry.eventType,
      location: entry.location,
      note: entry.note,
      linkedTransactionId: entry.linkedTransactionId,
      synced: 0,
    );
    await db.insert(
      'daily_logs',
      normalized.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateDailyLog(DailyLogEntry entry) async {
    final db = await database;
    final normalized = DailyLogEntry(
      id: entry.id,
      dateUtc: _ensureUtcIso(entry.dateUtc),
      activityTitle: entry.activityTitle,
      eventType: entry.eventType,
      location: entry.location,
      note: entry.note,
      linkedTransactionId: entry.linkedTransactionId,
      synced: 0,
    );
    await db.update(
      'daily_logs',
      normalized.toMap(),
      where: 'id = ?',
      whereArgs: [normalized.id],
    );
  }

  Future<void> deleteDailyLog(String id) async {
    final db = await database;
    await db.delete('daily_logs', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<DailyLogEntry>> getUnsyncedDailyLogs() async {
    final db = await database;
    final rows = await db.query(
      'daily_logs',
      where: 'synced = 0',
      orderBy: 'date_utc ASC',
    );
    return rows.map(DailyLogEntry.fromMap).toList();
  }

  Future<void> markDailyLogsSynced(List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final id in ids) {
      batch.update(
        'daily_logs',
        {'synced': 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> upsertRemoteDailyLog(DailyLogEntry entry) async {
    final db = await database;
    final normalized = DailyLogEntry(
      id: entry.id,
      dateUtc: _ensureUtcIso(entry.dateUtc),
      activityTitle: entry.activityTitle,
      eventType: entry.eventType,
      location: entry.location,
      note: entry.note,
      linkedTransactionId: entry.linkedTransactionId,
      synced: 1,
    );
    await db.insert(
      'daily_logs',
      normalized.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  String _ensureUtcIso(String dateValue) {
    if (dateValue.endsWith('Z')) return dateValue;
    return AppDateUtils.toUtcIso(DateTime.parse(dateValue));
  }
}
