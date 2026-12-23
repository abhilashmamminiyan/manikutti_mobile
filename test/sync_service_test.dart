import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/models/daily_log_entry.dart';
import 'package:manikutti_flutter/core/models/fixed_bill.dart';
import 'package:manikutti_flutter/core/models/transaction_entry.dart';
import 'package:manikutti_flutter/core/services/sync_service.dart';
import 'package:manikutti_flutter/core/utils/date_utils.dart';

void main() {
  group('SyncService additive merge & delete guards', () {
    test(
      'never overwrites pending edits or resurrects deleted transactions',
      () {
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
            id: 'tx_deleted',
            dateUtc: AppDateUtils.toUtcIso(DateTime(2026, 12, 22, 12)),
            type: 'expense',
            paymentMode: 'Online',
            amount: 500,
            category: 'Shopping',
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
          deletedLocalIds: {'tx_deleted'},
        );
        expect(toMerge.length, 1);
        expect(toMerge.single.id, 'tx_remote_only');
      },
    );

    test('never resurrects deleted daily logs or fixed bills', () {
      final remoteLogs = [
        DailyLogEntry(
          id: 'log_deleted',
          dateUtc: AppDateUtils.toUtcIso(DateTime(2027, 1, 1)),
          activityTitle: 'Deleted',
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
      expect(
        SyncService.selectRemoteLogsToMerge(
          pendingLocalIds: const {},
          remoteItems: remoteLogs,
          deletedLocalIds: {'log_deleted'},
        ).single.id,
        'log_new',
      );

      final remoteBills = [
        const FixedBill(
          id: 'bill_deleted',
          title: 'Old Bill',
          defaultAmount: 100,
          category: 'Other',
          dueDay: 1,
        ),
        const FixedBill(
          id: 'fixed_home_loan',
          title: 'Home Loan',
          defaultAmount: 12500,
          category: 'Home Loan',
          dueDay: 5,
        ),
      ];
      expect(
        SyncService.selectRemoteBillsToMerge(
          remoteItems: remoteBills,
          deletedLocalIds: {'bill_deleted'},
        ).single.id,
        'fixed_home_loan',
      );
    });
  });
}
