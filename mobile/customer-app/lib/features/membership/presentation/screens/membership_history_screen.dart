import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/membership_entities.dart';
import '../providers/membership_providers.dart';

/// Paginated ledger of customer membership purchase, renewal, and upgrade transactions.
class MembershipHistoryScreen extends ConsumerStatefulWidget {
  const MembershipHistoryScreen({super.key});

  @override
  ConsumerState<MembershipHistoryScreen> createState() =>
      _MembershipHistoryScreenState();
}

class _MembershipHistoryScreenState
    extends ConsumerState<MembershipHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(membershipProvider.notifier).loadHistory(forceRefresh: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final memState = ref.watch(membershipProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Membership Payment History')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref
              .read(membershipProvider.notifier)
              .loadHistory(forceRefresh: true),
          child: _buildContent(context, memState),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, MembershipState memState) {
    if (memState.isLoadingHistory && memState.history.isEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: 4,
        itemBuilder: (_, __) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: ShimmerBox(height: 88, borderRadius: AppRadius.lgAll),
        ),
      );
    }

    if (memState.errorMessage != null && memState.history.isEmpty) {
      return BuildoraErrorState(
        message: memState.errorMessage!,
        onRetry: () => ref
            .read(membershipProvider.notifier)
            .loadHistory(forceRefresh: true),
      );
    }

    if (memState.history.isEmpty) {
      return BuildoraEmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No Membership Transactions',
        subtitle: 'Purchases, renewals, and upgrades will appear here.',
        actionLabel: 'Explore Plans',
        onAction: () => context.go(RouteNames.membership),
      );
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: ResponsiveContainer(
        maxWidth: 720,
        child: Column(
          children: [
            for (final tx in memState.history) ...[
              _HistoryTile(
                tx: tx,
                isReconciling: memState.reconcilingTxId == tx.id,
                onTap: () =>
                    context.push(RouteNames.membershipTransactionDetail(tx.id)),
                onReconcile: tx.isPending
                    ? () => ref
                        .read(membershipProvider.notifier)
                        .reconcileTransaction(tx.id)
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (memState.historyHasMore)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: OutlinedButton(
                  onPressed: memState.isLoadingMoreHistory
                      ? null
                      : () => ref
                          .read(membershipProvider.notifier)
                          .loadMoreHistory(),
                  child: Text(
                    memState.isLoadingMoreHistory ? 'Loading...' : 'Load More',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final MembershipTransaction tx;
  final bool isReconciling;
  final VoidCallback onTap;
  final VoidCallback? onReconcile;

  const _HistoryTile({
    required this.tx,
    required this.isReconciling,
    required this.onTap,
    this.onReconcile,
  });

  @override
  Widget build(BuildContext context) {
    final inr = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.lgAll,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${tx.planName} • ${tx.action}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Text(
                  inr.format(tx.amount),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandBlue900,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  tx.createdAt != null
                      ? DateFormat('dd MMM yyyy, hh:mm a')
                          .format(tx.createdAt!.toLocal())
                      : tx.referenceNumber,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
                StatusBadge.fromStatus(tx.paymentStatus),
              ],
            ),
            if (onReconcile != null) ...[
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                onPressed: isReconciling ? null : onReconcile,
                icon: const Icon(Icons.sync_rounded, size: 16),
                label: Text(isReconciling ? 'Verifying...' : 'Refresh Status'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
