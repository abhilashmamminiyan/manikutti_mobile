import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/core/models/daily_log_entry.dart';
import 'package:manikutti_flutter/core/models/fixed_bill.dart';
import 'package:manikutti_flutter/core/models/transaction_entry.dart';
import 'package:manikutti_flutter/core/services/csv_export_service.dart';
import 'package:manikutti_flutter/core/utils/date_utils.dart';

void main() {
  group('CsvExportService', () {
    test('escapes commas, quotes, and newlines per RFC-4180', () {
      expect(CsvExportService.escapeField('simple'), 'simple');
      expect(CsvExportService.escapeField('Tea, snacks'), '"Tea, snacks"');
      expect(CsvExportService.escapeField('He said "hi"'), '"He said ""hi"""');
      expect(CsvExportService.escapeField('line1\nline2'), '"line1\nline2"');
    });

    test('builds Google Sheets-ready Transactions CSV', () {
      final csv = CsvExportService.buildTransactionsCsv([
        TransactionEntry(
          id: 'tx_1',
          dateUtc: AppDateUtils.toUtcIso(DateTime(2026, 12, 22, 18, 30)),
          type: 'expense',
          paymentMode: 'Cash',
          amount: 250,
          category: 'Food',
          note: 'Lunch, tea',
          location: 'Office',
        ),
      ]);

      final lines = csv.trim().split('\n');
      expect(
        lines.first,
        'ID,DateUTC,DateLocal,Type,IncomeKind,PaymentMode,Amount,Category,Note,Location,FixedBillId,Synced',
      );
      expect(lines[1], contains('tx_1'));
      expect(lines[1], contains('Cash'));
      expect(lines[1], contains('"Lunch, tea"'));
    });

    test('builds Daily Logs and Fixed Bills CSVs', () {
      final diaryCsv = CsvExportService.buildDailyLogsCsv([
        DailyLogEntry(
          id: 'log_1',
          dateUtc: AppDateUtils.toUtcIso(DateTime(2026, 12, 22, 10)),
          activityTitle: 'Visited GF',
          eventType: 'Visit',
          location: 'Kochi',
          note: 'Weekend trip',
        ),
      ]);
      expect(diaryCsv, contains('ActivityTitle,EventType,Location'));
      expect(diaryCsv, contains('Visited GF,Visit,Kochi,Weekend trip'));

      final billsCsv = CsvExportService.buildFixedBillsCsv([
        const FixedBill(
          id: 'fixed_home_loan',
          title: 'Home Loan',
          defaultAmount: 12500,
          category: 'Home Loan',
          dueDay: 5,
        ),
      ]);
      expect(
        billsCsv,
        contains('ID,Title,DefaultAmount,Category,DueDay,IsActive'),
      );
      expect(
        billsCsv,
        contains('fixed_home_loan,Home Loan,12500,Home Loan,5,1'),
      );
    });
  });
}
