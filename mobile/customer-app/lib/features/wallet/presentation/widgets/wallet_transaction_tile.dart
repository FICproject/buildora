import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/wallet_entities.dart';

/// Shared ledger tile rendered in both Wallet Overview and Full Transaction History.
class WalletTransactionTile extends StatelessWidget {
  final WalletTransactionEntity transaction;
  final VoidCallback onTap;
  final VoidCallback? onReconcileTap;
  final bool isReconciling;

  const WalletTransactionTile({
    super.key,
    required this.transaction,
    required this.onTap,
    this.onReconcileTap,
    this.isReconciling = false,
  });

  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy, hh:mm a');

  @override
  Widget build(BuildContext context) {
    final isCredit = transaction.isCredit;
    final amountPrefix = isCredit ? '+' : '-';
    final amountColor = isCredit ? AppColors.success : AppColors.error;
    final canReconcile = transaction.status.isPendingConfirmation &&
        transaction.category == WalletTransactionCategory.topup &&
        onReconcileTap != null;

    return Material(
      color: AppColors.surfaceWhite,
      borderRadius: AppRadius.lgAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lgAll,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CategoryIconBadge(
                    category: transaction.category,
                    isCredit: isCredit,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          transaction.description.isNotEmpty
                              ? transaction.description
                              : transaction.category.displayLabel,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              transaction.category.displayLabel,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            if (transaction.orderId != null &&
                                transaction.orderId!.isNotEmpty) ...[
                              const Text(
                                '•',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                '#${transaction.orderId}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: AppColors.brandBlue800,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ],
                            if (transaction.category ==
                                    WalletTransactionCategory.reward &&
                                transaction.rewardPoints > 0) ...[
                              const Text(
                                '•',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                '+${transaction.rewardPoints} pts',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: AppColors.brandOrange700,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ],
                            const Text(
                              '•',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              _formatTimestamp(transaction.createdAt),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$amountPrefix${AppConstants.formatInr(transaction.amount)}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: amountColor,
                            ),
                      ),
                      const SizedBox(height: 4),
                      StatusBadge.fromStatus(
                        transaction.category ==
                                    WalletTransactionCategory.reward &&
                                transaction.status.isVerifiedCompleted
                            ? 'CREDITED'
                            : transaction.status.displayLabel,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Ref: ${transaction.referenceNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ),
                  Text(
                    'Bal: ${AppConstants.formatInr(transaction.balanceAfter)}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.brandBlue900,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
              if (canReconcile) ...[
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: isReconciling ? null : onReconcileTap,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: const BorderSide(color: AppColors.brandBlue600),
                    ),
                    icon: isReconciling
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.sync_rounded,
                            size: 16,
                            color: AppColors.brandBlue700,
                          ),
                    label: Text(
                      isReconciling ? 'Checking...' : 'Check Status',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandBlue700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatTimestamp(String raw) {
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return raw.isEmpty ? 'Just now' : raw;
    return _dateFmt.format(parsed);
  }
}

class _CategoryIconBadge extends StatelessWidget {
  final WalletTransactionCategory category;
  final bool isCredit;

  const _CategoryIconBadge({
    required this.category,
    required this.isCredit,
  });

  @override
  Widget build(BuildContext context) {
    final icon = switch (category) {
      WalletTransactionCategory.topup => Icons.add_card_rounded,
      WalletTransactionCategory.checkout => Icons.shopping_bag_outlined,
      WalletTransactionCategory.refund => Icons.replay_circle_filled_outlined,
      WalletTransactionCategory.reward => Icons.stars_rounded,
      WalletTransactionCategory.cashback ||
      WalletTransactionCategory.referral ||
      WalletTransactionCategory.promo =>
        Icons.card_giftcard_rounded,
      WalletTransactionCategory.reversal => Icons.undo_rounded,
      WalletTransactionCategory.adjustment => Icons.tune_rounded,
      WalletTransactionCategory.other => Icons.account_balance_wallet_outlined,
    };

    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: isCredit ? AppColors.successBg : AppColors.errorBg,
        borderRadius: AppRadius.mdAll,
      ),
      child: Icon(
        icon,
        size: 20,
        color: isCredit ? AppColors.success : AppColors.error,
      ),
    );
  }
}
