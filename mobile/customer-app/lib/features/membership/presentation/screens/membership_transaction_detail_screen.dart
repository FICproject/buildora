import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/membership_entities.dart';
import '../providers/membership_providers.dart';

final _membershipTxDetailProvider =
    FutureProvider.autoDispose.family<MembershipTransaction, String>((ref, id) {
  return ref.watch(membershipRepositoryProvider).fetchTransactionDetail(id);
});

/// Detailed receipt screen for a membership transaction (`RouteNames.membershipTransactionDetail`).
class MembershipTransactionDetailScreen extends ConsumerWidget {
  final String transactionId;

  const MembershipTransactionDetailScreen({
    super.key,
    required this.transactionId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txAsync = ref.watch(_membershipTxDetailProvider(transactionId));
    final memState = ref.watch(membershipProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Membership Receipt')),
      body: SafeArea(
        child: txAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => BuildoraErrorState(
            message: e.toString().replaceFirst('Exception: ', ''),
            onRetry: () =>
                ref.invalidate(_membershipTxDetailProvider(transactionId)),
          ),
          data: (tx) {
            final inr = NumberFormat.currency(
              locale: 'en_IN',
              symbol: '₹',
              decimalDigits: 0,
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: ResponsiveContainer(
                maxWidth: 640,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: AppRadius.xlAll,
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppShadows.card,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              tx.planName,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          StatusBadge.fromStatus(tx.paymentStatus),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _DetailRow('Amount Paid', inr.format(tx.amount)),
                      _DetailRow('Action', tx.action),
                      _DetailRow('Reference', tx.referenceNumber),
                      if (tx.fromPlanCode != null)
                        _DetailRow('Previous Plan', tx.fromPlanCode!),
                      if (tx.razorpayOrderId != null)
                        _DetailRow('Razorpay Order ID', tx.razorpayOrderId!),
                      if (tx.razorpayPaymentId != null)
                        _DetailRow(
                            'Razorpay Payment ID', tx.razorpayPaymentId!),
                      if (tx.paymentChannelDetails != null)
                        _DetailRow(
                            'Payment Channel', tx.paymentChannelDetails!),
                      if (tx.verifiedBy != null)
                        _DetailRow('Verified By', tx.verifiedBy!),
                      if (tx.startedAt != null)
                        _DetailRow(
                          'Activated At',
                          DateFormat('dd MMM yyyy')
                              .format(tx.startedAt!.toLocal()),
                        ),
                      if (tx.expiresAt != null)
                        _DetailRow(
                          'Expires At',
                          DateFormat('dd MMM yyyy')
                              .format(tx.expiresAt!.toLocal()),
                        ),
                      if (tx.failureReason != null &&
                          tx.failureReason!.isNotEmpty)
                        _DetailRow('Failure Reason', tx.failureReason!),
                      if (tx.isPending) ...[
                        const SizedBox(height: AppSpacing.lg),
                        BuildoraPrimaryButton(
                          label: memState.reconcilingTxId == tx.id
                              ? 'Reconciling Payment...'
                              : 'Verify Payment Status',
                          isLoading: memState.reconcilingTxId == tx.id,
                          onPressed: () async {
                            await ref
                                .read(membershipProvider.notifier)
                                .reconcileTransaction(tx.id);
                            ref.invalidate(
                                _membershipTxDetailProvider(transactionId));
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
