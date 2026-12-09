import 'package:flutter_test/flutter_test.dart';
import 'package:manikutti_flutter/models/transaction_model.dart';
import 'package:manikutti_flutter/services/bank_balance_service.dart';
import 'package:manikutti_flutter/services/feature_flag_service.dart';
import 'package:manikutti_flutter/services/screenshot_extractor_service.dart';
import 'package:manikutti_flutter/services/screenshot_payee_rule_service.dart';
import 'package:manikutti_flutter/services/voice_expense_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Primary Bank Default & Account Digits', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('defaults primary bank account to Canara Bank', () async {
      await BankBalanceService.instance.init();
      expect(
        await BankBalanceService.instance.getDefaultBank(),
        equals(TransactionModel.bankCanara),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(BankBalanceService.keyDefaultBank),
        equals(TransactionModel.bankCanara),
      );
    });

    test('persists bank last-4 digits and switches default bank', () async {
      await BankBalanceService.instance.setDefaultBank(
        TransactionModel.bankSbi,
      );
      expect(
        await BankBalanceService.instance.getDefaultBank(),
        equals(TransactionModel.bankSbi),
      );
      await BankBalanceService.instance.setBankDigits(
        TransactionModel.bankCanara,
        '4821',
      );
      expect(
        await BankBalanceService.instance.getBankDigits(
          TransactionModel.bankCanara,
        ),
        equals('4821'),
      );
    });
  });

  group('Voice Expense Bank Default', () {
    test('defaults to Canara Bank when no bank is spoken', () {
      final parsed = VoiceExpenseService.instance.parseLocally(
        '100 roopa petrol',
      );
      expect(parsed['bankAccount'], equals(TransactionModel.bankCanara));
      expect(parsed['amount'], equals(100.0));
    });

    test('respects explicit SBI mention in speech', () {
      final parsed = VoiceExpenseService.instance.parseLocally(
        '250 food from sbi',
      );
      expect(parsed['bankAccount'], equals(TransactionModel.bankSbi));
    });
  });

  group('Payee Rule Bank Override', () {
    test('applies rule bankAccount and customNote over OCR extraction', () {
      final rule = ScreenshotPayeeRule(
        id: 'r1',
        label: 'Home Loan EMI',
        matchPatterns: const ['9876543210', 'nisha'],
        category: 'Home Loan',
        target: ScreenshotLedgerTarget.homeLoan,
        customNote: 'Monthly Home Loan Share',
        bankAccount: TransactionModel.bankCanara,
      );

      final ocr = ExtractedReceiptData(
        amount: 12500,
        category: 'Other',
        merchant: 'Nisha P',
        note: 'Paid to Nisha P',
        type: 'Expense',
        bankAccount: 'SBI',
        date: DateTime.utc(2026, 12, 5),
        confidence: 0.7,
        source: 'local_offline',
        rawOcrText: 'Paid ₹12,500 to Nisha 9876543210',
      );

      final applied = ScreenshotExtractorService.instance.applyPayeeRuleSync(
        ocr,
        [rule],
      );
      expect(applied.bankAccount, equals(TransactionModel.bankCanara));
      expect(applied.note, equals('Monthly Home Loan Share'));
      expect(applied.category, equals('Home Loan'));
    });
  });

  group('FeatureFlagService Admin & Simple Mode', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test(
      'Admin keeps full personal ledger access even if server sends partial map',
      () async {
        await FeatureFlagService.instance.clear();
        await FeatureFlagService.instance.updateFromServer(
          roleName: 'Admin',
          permissions: {'bank_balances': false, 'salary_tracking': false},
          aiEnabled: true,
        );
        expect(FeatureFlagService.instance.hasPersonalLedger, isTrue);
        expect(
          FeatureFlagService.instance.isEnabled(FeatureKeys.bankBalances),
          isTrue,
        );
      },
    );

    test('persists Simple Daily View toggle', () async {
      await FeatureFlagService.instance.setSimpleMode(true);
      expect(FeatureFlagService.instance.isSimpleMode, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('simple_home_mode_v1'), isTrue);
    });
  });
}
