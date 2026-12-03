import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/earnings_models.dart';
import '../../domain/earnings_validators.dart';

final NumberFormat _inrFmt = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

String formatInr(double amount) => _inrFmt.format(amount.round());

class SettlementStatusBadge extends StatelessWidget {
  const SettlementStatusBadge({
    super.key,
    required this.status,
  });

  final SettlementStatusFilter status;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg) = switch (status) {
      SettlementStatusFilter.paid => (AppColors.success, AppColors.successSoft),
      SettlementStatusFilter.failed || SettlementStatusFilter.reversed => (
          AppColors.danger,
          AppColors.dangerSoft
        ),
      SettlementStatusFilter.processing => (AppColors.info, AppColors.infoSoft),
      SettlementStatusFilter.pending || SettlementStatusFilter.all => (
          AppColors.warning,
          AppColors.warningSoft
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Text(
        status.label,
        style: AppTextStyles.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class BankVerificationBadge extends StatelessWidget {
  const BankVerificationBadge({
    super.key,
    required this.bank,
  });

  final MaskedBankAccount bank;

  @override
  Widget build(BuildContext context) {
    final String label = bank.isVerified
        ? 'Verified'
        : bank.isRejected
            ? 'Rejected'
            : 'Pending Verification';
    final (Color fg, Color bg) = bank.isVerified
        ? (AppColors.success, AppColors.successSoft)
        : bank.isRejected
            ? (AppColors.danger, AppColors.dangerSoft)
            : (AppColors.warning, AppColors.warningSoft);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

Future<double?> showPayoutRequestDialog(
  BuildContext context,
  FinancialSummaryModel summary,
) {
  final amountController = TextEditingController(
    text: summary.availableBalance.round().toString(),
  );
  String? errorText;
  var confirmed = false;

  return showDialog<double>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Request Settlement Payout'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Available Eligible Balance: ${formatInr(summary.availableBalance)}',
                style: AppTextStyles.labelLarge.copyWith(
                  color: AppColors.success,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Destination: ${summary.bankAccount.bankName} (${summary.bankAccount.accountNumberMasked}) · IFSC ${summary.bankAccount.ifsc}',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Payout Amount (INR) *',
                  border: const OutlineInputBorder(),
                  errorText: errorText,
                  suffixIcon: TextButton(
                    onPressed: () {
                      amountController.text =
                          summary.availableBalance.round().toString();
                      setState(() => errorText = null);
                    },
                    child: const Text('MAX'),
                  ),
                ),
                onChanged: (_) {
                  if (errorText != null) setState(() => errorText = null);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                value: confirmed,
                onChanged: (v) => setState(() {
                  confirmed = v == true;
                  errorText = null;
                }),
                title: const Text(
                  'Confirm NEFT/RTGS payout request to my verified bank account',
                  style: AppTextStyles.caption,
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final amtErr = EarningsValidators.validatePayoutAmount(
                amountController.text,
                availableBalance: summary.availableBalance,
              );
              if (amtErr != null) {
                setState(() => errorText = amtErr);
                return;
              }
              if (!confirmed) {
                setState(
                  () => errorText = 'Please confirm payout authorization.',
                );
                return;
              }
              Navigator.of(ctx).pop(double.parse(amountController.text.trim()));
            },
            child: const Text('Submit Payout'),
          ),
        ],
      ),
    ),
  );
}

class BankDetailsFormInput {
  const BankDetailsFormInput({
    required this.accountHolderName,
    required this.bankName,
    required this.accountNumber,
    required this.ifsc,
    required this.accountType,
  });

  final String accountHolderName;
  final String bankName;
  final String accountNumber;
  final String ifsc;
  final String accountType;
}

Future<BankDetailsFormInput?> showUpdateBankDetailsDialog(
  BuildContext context,
  MaskedBankAccount existing,
) {
  final holderCtrl = TextEditingController(text: existing.accountHolderName);
  final bankCtrl = TextEditingController(text: existing.bankName);
  final accCtrl = TextEditingController();
  final confirmAccCtrl = TextEditingController();
  final ifscCtrl = TextEditingController(text: existing.ifsc);
  var accountType = existing.accountType == 'SAVINGS' ? 'SAVINGS' : 'CURRENT';
  String? errorText;

  return showDialog<BankDetailsFormInput>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Update Settlement Bank Account'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Changing account number or IFSC resets verification to Pending until reviewed by Admin.',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: holderCtrl,
                decoration: const InputDecoration(
                  labelText: 'Beneficiary / Account Holder Name *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: bankCtrl,
                decoration: const InputDecoration(
                  labelText: 'Bank Name *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: accCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'New Account Number *',
                  hintText: existing.accountNumberMasked.isNotEmpty
                      ? 'Current: ${existing.accountNumberMasked}'
                      : '9-18 digit account number',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: confirmAccCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Confirm Account Number *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: ifscCtrl,
                textCapitalization: TextCapitalization.characters,
                maxLength: 11,
                decoration: const InputDecoration(
                  labelText: 'IFSC Code *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              DropdownButtonFormField<String>(
                initialValue: accountType,
                decoration: const InputDecoration(
                  labelText: 'Account Type',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(
                    value: 'CURRENT',
                    child: Text('Current Account'),
                  ),
                  DropdownMenuItem<String>(
                    value: 'SAVINGS',
                    child: Text('Savings Account'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => accountType = v);
                },
              ),
              if (errorText != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  errorText!,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final err = EarningsValidators.validateAccountHolder(
                    holderCtrl.text,
                  ) ??
                  EarningsValidators.validateBankName(bankCtrl.text) ??
                  EarningsValidators.validateBankAccount(accCtrl.text) ??
                  EarningsValidators.validateConfirmBankAccount(
                    accCtrl.text,
                    confirmAccCtrl.text,
                  ) ??
                  EarningsValidators.validateIfsc(ifscCtrl.text);
              if (err != null) {
                setState(() => errorText = err);
                return;
              }
              Navigator.of(ctx).pop(
                BankDetailsFormInput(
                  accountHolderName: holderCtrl.text.trim(),
                  bankName: bankCtrl.text.trim(),
                  accountNumber: accCtrl.text.trim(),
                  ifsc: ifscCtrl.text.trim().toUpperCase(),
                  accountType: accountType,
                ),
              );
            },
            child: const Text('Save Bank Details'),
          ),
        ],
      ),
    ),
  );
}
