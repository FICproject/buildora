import '../../kyc/domain/kyc_validators.dart';
import '../data/models/earnings_models.dart';

/// Financial & bank validation rules reusing [KycValidators] and
/// matching backend payout eligibility checks.
abstract final class EarningsValidators {
  static String? getPayoutBlockingReason(FinancialSummaryModel summary) {
    if (!summary.bankAccount.hasAccount) {
      return 'Register a bank account before requesting a payout.';
    }
    if (!summary.bankAccount.isVerified) {
      return summary.bankAccount.isRejected
          ? 'Bank verification rejected: ${summary.bankAccount.rejectionReason ?? 'Update bank details and resubmit.'}'
          : 'Your bank account must be verified by Admin before requesting payouts.';
    }
    if (summary.availableBalance <= 0) {
      return 'No eligible delivered balance available for payout request.';
    }
    return null;
  }

  static bool canRequestPayout(FinancialSummaryModel summary) =>
      getPayoutBlockingReason(summary) == null;

  static String? validatePayoutAmount(
    String rawAmount, {
    required double availableBalance,
  }) {
    final trimmed = rawAmount.trim();
    if (trimmed.isEmpty) {
      return 'Enter a payout amount (or tap Max).';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed <= 0) {
      return 'Payout amount must be greater than zero.';
    }
    if (parsed > availableBalance) {
      return 'Requested amount exceeds available balance (₹${availableBalance.toStringAsFixed(0)}).';
    }
    return null;
  }

  static String? validateAccountHolder(String raw) {
    final clean = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) {
      return 'Account Beneficiary Name is required.';
    }
    if (clean.length < 2 || clean.length > 80) {
      return 'Account Beneficiary Name must be between 2 and 80 characters.';
    }
    return null;
  }

  static String? validateBankName(String raw) {
    final res = KycValidators.validateBankName(raw);
    return res.isValid ? null : res.error;
  }

  static String? validateBankAccount(String raw) {
    final res = KycValidators.validateBankAccount(raw);
    return res.isValid ? null : res.error;
  }

  static String? validateConfirmBankAccount(
    String accountNumber,
    String confirmAccountNumber,
  ) {
    final res = KycValidators.validateConfirmBankAccount(
      accountNumber,
      confirmAccountNumber,
    );
    return res.isValid ? null : res.error;
  }

  static String? validateIfsc(String raw) {
    final res = KycValidators.validateIfsc(raw);
    return res.isValid ? null : res.error;
  }

  static String maskBankAccount(String? accountNumber) =>
      KycValidators.maskBankAccount(accountNumber);
}
