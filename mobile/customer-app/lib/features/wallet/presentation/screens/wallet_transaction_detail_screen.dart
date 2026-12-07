import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/wallet_entities.dart';
import '../providers/wallet_providers.dart';

/// Detailed receipt & audit view for a single Buildora Cash transaction
/// (`${RouteNames.wallet}/transactions/:id`).
class WalletTransactionDetailScreen extends ConsumerStatefulWidget {
  final String transactionId;

  const WalletTransactionDetailScreen({
    super.key,
    required this.transactionId,
  });

  @override
  ConsumerState<WalletTransactionDetailScreen> createState() =>
      _WalletTransactionDetailScreenState();
}

class _WalletTransactionDetailScreenState
    extends ConsumerState<WalletTransactionDetailScreen> {
  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy, hh:mm a');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(walletProvider.notifier)
            .loadTransactionDetail(widget.transactionId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final detailState = ref.watch(walletTransactionDetailsProvider);
    final walletState = ref.watch(walletProvider);
    final tx = detailState.transaction;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Transaction Details'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth =
                constraints.maxWidth >= 720 ? 640.0 : constraints.maxWidth;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: detailState.isLoading && tx == null
                      ? const Column(
                          children: [
                            ShimmerBox(height: 140),
                            SizedBox(height: AppSpacing.md),
                            ShimmerBox(height: 240),
                          ],
                        )
                      : tx == null
                          ? BuildoraErrorState(
                              message: walletState.errorMessage ??
                                  'Wallet transaction could not be loaded.',
                              onRetry: () => ref
                                  .read(walletProvider.notifier)
                                  .loadTransactionDetail(widget.transactionId),
                            )
                          : _buildDetailBody(context, tx, walletState),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDetailBody(
    BuildContext context,
    WalletTransactionEntity tx,
    WalletUiState walletState,
  ) {
    final isCredit = tx.isCredit;
    final prefix = isCredit ? '+' : '-';
    final amountColor = isCredit ? AppColors.success : AppColors.error;
    final canReconcile = tx.status.isPendingConfirmation &&
        tx.category == WalletTransactionCategory.topup;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              StatusBadge.fromStatus(tx.status.displayLabel),
              const SizedBox(height: AppSpacing.md),
              Text(
                '$prefix${AppConstants.formatInr(tx.amount)}',
                key: const Key('wallet_tx_detail_amount'),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: amountColor,
                    ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                tx.description.isNotEmpty
                    ? tx.description
                    : tx.category.displayLabel,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              _DetailRow(label: 'Category', value: tx.category.displayLabel),
              if (tx.rewardPoints > 0)
                _DetailRow(
                  label: 'Reward Points',
                  value:
                      '+${tx.rewardPoints} pts (= ${AppConstants.formatInr(tx.amount)})',
                ),
              _DetailRow(label: 'Reference ID', value: tx.referenceNumber),
              _DetailRow(
                label: 'Closing Balance',
                value: AppConstants.formatInr(tx.balanceAfter),
              ),
              _DetailRow(
                label: 'Timestamp',
                value: _formatDate(tx.createdAt),
              ),
              if (tx.walletCreditRef != null && tx.walletCreditRef!.isNotEmpty)
                _DetailRow(
                  label: 'Wallet Credit Ref',
                  value: tx.walletCreditRef!,
                ),
              if (tx.paymentMethod != null && tx.paymentMethod!.isNotEmpty)
                _DetailRow(
                  label: 'Payment Method',
                  value: tx.paymentChannelDetails?.isNotEmpty == true
                      ? '${tx.paymentMethod} (${tx.paymentChannelDetails})'
                      : tx.paymentMethod!,
                ),
              if (tx.razorpayOrderId != null && tx.razorpayOrderId!.isNotEmpty)
                _DetailRow(
                  label: 'Razorpay Order ID',
                  value: tx.razorpayOrderId!,
                ),
              if (tx.razorpayPaymentId != null &&
                  tx.razorpayPaymentId!.isNotEmpty)
                _DetailRow(
                  label: 'Razorpay Payment ID',
                  value: tx.razorpayPaymentId!,
                ),
              if (tx.orderId != null && tx.orderId!.isNotEmpty)
                _DetailRow(label: 'Linked Order', value: tx.orderId!),
              if (tx.failureReason != null && tx.failureReason!.isNotEmpty)
                _DetailRow(label: 'Failure Note', value: tx.failureReason!),
            ],
          ),
        ),
        if (canReconcile) ...[
          const SizedBox(height: AppSpacing.lg),
          BuildoraButton(
            label: 'Check Razorpay Verification Status',
            variant: BuildoraButtonVariant.navy,
            leadingIcon: Icons.sync_rounded,
            isLoading: walletState.reconcilingTxId == tx.id,
            onPressed: () async {
              final outcome = await ref
                  .read(walletProvider.notifier)
                  .reconcilePendingTopup(tx.id);
              if (!context.mounted) return;
              await ref
                  .read(walletProvider.notifier)
                  .loadTransactionDetail(widget.transactionId);
              if (!context.mounted || outcome == null) return;
              BuildoraFeedback.showSnackbar(
                context,
                message: outcome.verified
                    ? 'Top-up confirmed & credited to Buildora Cash.'
                    : outcome.message.isNotEmpty
                        ? outcome.message
                        : 'Status updated.',
                tone: outcome.verified
                    ? BuildoraFeedbackTone.success
                    : BuildoraFeedbackTone.info,
              );
            },
          ),
        ],
        if (tx.orderId != null && tx.orderId!.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          BuildoraButton(
            label: 'View Linked Order',
            variant: BuildoraButtonVariant.outline,
            leadingIcon: Icons.receipt_long_rounded,
            onPressed: () => context.push('${RouteNames.orders}/${tx.orderId}'),
          ),
        ],
      ],
    );
  }

  String _formatDate(String raw) {
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return raw;
    return _dateFmt.format(parsed);
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: SelectableText(
              value,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
