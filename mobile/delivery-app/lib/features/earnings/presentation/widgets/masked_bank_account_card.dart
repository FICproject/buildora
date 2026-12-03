import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/earnings_entities.dart';

class MaskedBankAccountCard extends StatelessWidget {
  final MaskedBankAccountInfo bank;
  final VoidCallback? onManageInKyc;

  const MaskedBankAccountCard({
    super.key,
    required this.bank,
    this.onManageInKyc,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tone = switch (bank.verificationStatus.toUpperCase()) {
      'VERIFIED' => AppStatusTone.success,
      'REJECTED' => AppStatusTone.error,
      'PENDING_VERIFICATION' => AppStatusTone.warning,
      _ => AppStatusTone.neutral,
    };

    return AppCard(
      key: const Key('earnings_bank_card'),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Payout Bank Account',
            subtitle: 'Registered via Partner KYC verification',
            trailing: AppStatusBadge(
              label: bank.verificationStatus.replaceAll('_', ' '),
              tone: tone,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (!bank.isRegistered)
            Text(
              'No payout bank account is registered yet.',
              style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
            )
          else ...[
            _BankRow(
              label: 'Account Holder',
              value: bank.accountHolderName ?? '--',
            ),
            _BankRow(label: 'Bank', value: bank.bankName ?? '--'),
            _BankRow(
              label: 'Account Number',
              value: bank.accountNumberMasked ?? '--',
            ),
            _BankRow(label: 'IFSC', value: bank.ifsc ?? '--'),
            if (bank.accountType != null)
              _BankRow(label: 'Type', value: bank.accountType!),
          ],
          if (bank.bankProofRejectionReason != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Bank Proof Rejected: ${bank.bankProofRejectionReason}',
                style: textTheme.bodySmall?.copyWith(color: AppColors.error),
              ),
            ),
          ],
          if (bank.canEditInKyc && onManageInKyc != null) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              key: const Key('earnings_manage_bank_kyc_btn'),
              onPressed: onManageInKyc,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Update Bank Proof in KYC'),
            ),
          ] else if (bank.editLockReason != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              bank.editLockReason!,
              style: textTheme.labelSmall?.copyWith(color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _BankRow extends StatelessWidget {
  final String label;
  final String value;

  const _BankRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
