import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/models/daily_log_entry.dart';
import 'package:manikutti_flutter/core/models/transaction_entry.dart';
import 'package:manikutti_flutter/core/services/sync_service.dart';
import 'package:manikutti_flutter/core/utils/date_utils.dart';

void main() {
  group('SyncService additive merge guards', () {
    test('never overwrites pending local transactions with remote rows', () {
      final remote = [
        TransactionEntry(
          id: 'tx_local_pending',
          dateUtc: AppDateUtils.toUtcIso(DateTime(2026, 12, 22, 10)),
          type: 'expense',
          paymentMode: 'Cash',
          amount: 100,
          category: 'Food',
          synced: 1,
        ),
        TransactionEntry(
          id: 'tx_remote_only',
          dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 2, 12)),
          type: 'income',
          incomeKind: 'Salary',
          paymentMode: 'Online',
          amount: 15000,
          category: 'Salary',
          synced: 1,
        ),
      ];

      final toMerge = SyncService.selectRemoteTransactionsToMerge(
        pendingLocalIds: {'tx_local_pending'},
        remoteItems: remote,
      );
      expect(toMerge.length, 1);
      expect(toMerge.single.id, 'tx_remote_only');
    });

    test('never overwrites pending local daily logs with remote rows', () {
      final remote = [
        DailyLogEntry(
          id: 'log_pending',
          dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 1)),
          activityTitle: 'Old remote',
          eventType: 'Personal',
          synced: 1,
        ),
        DailyLogEntry(
          id: 'log_new',
          dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 2)),
          activityTitle: 'Visited GF',
          eventType: 'Visit',
          location: 'Kochi',
          synced: 1,
        ),
      ];

      final toMerge = SyncService.selectRemoteLogsToMerge(
        pendingLocalIds: {'log_pending'},
        remoteItems: remote,
      );
      expect(toMerge.single.id, 'log_new');
    });
  });
}
