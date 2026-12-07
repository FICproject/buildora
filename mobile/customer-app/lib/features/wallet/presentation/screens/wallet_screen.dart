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
import '../widgets/wallet_transaction_tile.dart';

/// Main BUILDORA CASH Wallet hub (`RouteNames.wallet`).
/// Displays authoritative wallet balance, top-up entry, filterable ledger & reconciliation.
class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(walletProvider.notifier).loadWallet();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(walletProvider.notifier).onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(walletProvider);
    final balanceState = ref.watch(walletBalanceProvider);
    final txState = ref.watch(walletTransactionProvider);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Buildora Cash Wallet'),
        actions: [
          IconButton(
            key: const Key('wallet_refresh_btn'),
            tooltip: 'Refresh wallet balance',
            onPressed: walletState.isRefreshing
                ? null
                : () => ref
                    .read(walletProvider.notifier)
                    .loadWallet(forceRefresh: true),
            icon: walletState.isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(walletProvider.notifier).loadWallet(forceRefresh: true),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth =
                  constraints.maxWidth >= 720 ? 760.0 : constraints.maxWidth;

              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xxxl,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeroCard(
                          context: context,
                          balanceState: balanceState,
                          isLoading: walletState.isLoading &&
                              walletState.summary == null,
                        ),
                        if ((walletState.summary?.pendingRewardPoints ?? 0) >
                                0 ||
                            (walletState.summary?.blockedRewardPoints ?? 0) >
                                0 ||
                            (walletState.summary?.totalCreditedRewardPoints ??
                                    0) >
                                0) ...[
                          const SizedBox(height: AppSpacing.md),
                          _buildRewardsStatusCard(context, walletState),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        _buildWalletPolicyCard(context),
                        const SizedBox(height: AppSpacing.lg),
                        _buildFilterHeader(context, walletState),
                        const SizedBox(height: AppSpacing.sm),
                        _buildFilterChips(txState),
                        const SizedBox(height: AppSpacing.md),
                        _buildTransactionsBody(context, walletState, txState),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard({
    required BuildContext context,
    required ({
      double availableBalance,
      double pendingBalance,
      String currency,
      String lastUpdated,
      bool isLoading,
    }) balanceState,
    required bool isLoading,
  }) {
    if (isLoading) {
      return const ShimmerBox(height: 185);
    }

    return Container(
      key: const Key('wallet_balance_hero'),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.brandBlue950, AppColors.brandBlue800],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: AppRadius.xlAll,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.brandOrange500.withValues(alpha: 0.2),
                  borderRadius: AppRadius.smAll,
                  border: Border.all(
                    color: AppColors.brandOrange500.withValues(alpha: 0.5),
                  ),
                ),
                child: const Text(
                  'BUILDORA CASH',
                  style: TextStyle(
                    color: AppColors.brandOrange100,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                balanceState.currency,
                style: const TextStyle(
                  color: AppColors.brandBlue100,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          const Text(
            'Available Wallet Balance',
            style: TextStyle(
              color: AppColors.brandBlue100,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppConstants.formatInr(balanceState.availableBalance),
            key: const Key('wallet_available_balance_text'),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
          ),
          if (balanceState.pendingBalance > 0) ...[
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: AppRadius.smAll,
              ),
              child: Text(
                'Pending Clearance: ${AppConstants.formatInr(balanceState.pendingBalance)}',
                style: const TextStyle(
                  color: AppColors.brandOrange100,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (balanceState.lastUpdated.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Synced ${_formatSyncDate(balanceState.lastUpdated)}',
              style: const TextStyle(
                color: AppColors.brandBlue100,
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              BuildoraButton(
                key: const Key('wallet_add_money_btn'),
                label: 'Add Money',
                leadingIcon: Icons.add_rounded,
                variant: BuildoraButtonVariant.brandOrange,
                fullWidth: false,
                height: 42,
                onPressed: () => context.push('${RouteNames.wallet}/topup'),
              ),
              OutlinedButton.icon(
                key: const Key('wallet_full_history_btn'),
                onPressed: () =>
                    context.push('${RouteNames.wallet}/transactions'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
                ),
                icon: const Icon(Icons.receipt_long_rounded, size: 18),
                label: const Text('Full Ledger'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRewardsStatusCard(
    BuildContext context,
    WalletUiState walletState,
  ) {
    final s = walletState.summary;
    final pendingPts = s?.pendingRewardPoints ?? 0;
    final blockedPts = s?.blockedRewardPoints ?? 0;
    final creditedPts = s?.totalCreditedRewardPoints ?? 0;

    return Container(
      key: const Key('wallet_rewards_status_card'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.stars_rounded,
            size: 20,
            color: Color(0xFFD97706),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Product Reward Points ($creditedPts credited • $pendingPts pending)',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF92400E),
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  blockedPts > 0
                      ? '$blockedPts pts currently on hold (open return/dispute). Eligible rewards credit automatically 3 days after delivery.'
                      : 'Eligible product rewards credit automatically to your Buildora Wallet 3 days after successful delivery.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFFB45309),
                        height: 1.3,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWalletPolicyCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.brandBlue100),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.verified_user_outlined,
            size: 20,
            color: AppColors.brandBlue700,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Buildora Cash can be applied at checkout to pay partially or fully for verified orders. All credits and debits are verified by the Buildora server.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.brandBlue900,
                    height: 1.35,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterHeader(BuildContext context, WalletUiState walletState) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Recent Activity',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        if (walletState.totalTransactions > 0)
          StatusBadge(
            label: '${walletState.totalTransactions} TXNS',
            tone: StatusBadgeTone.neutral,
          ),
      ],
    );
  }

  Widget _buildFilterChips(
    ({
      List<WalletTransactionEntity> items,
      bool isLoading,
      bool isLoadingMore,
      bool hasMore,
      String filterType,
      String filterCategory,
      String filterStatus,
    }) txState,
  ) {
    final notifier = ref.read(walletProvider.notifier);

    final bool isAll = txState.filterType == 'ALL' &&
        txState.filterCategory == 'ALL' &&
        txState.filterStatus == 'ALL';
    final bool isCredits =
        txState.filterType == 'CREDIT' && txState.filterCategory == 'ALL';
    final bool isDebits = txState.filterType == 'DEBIT';
    final bool isRefunds = txState.filterCategory == 'REFUND';
    final bool isRewards = txState.filterCategory == 'REWARD';
    final bool isPending = txState.filterStatus == 'PENDING';

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _WalletFilterChip(
            key: const Key('wallet_filter_all'),
            label: 'All',
            selected: isAll,
            onTap: () => notifier.applyFilters(
              type: 'ALL',
              category: 'ALL',
              status: 'ALL',
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          _WalletFilterChip(
            key: const Key('wallet_filter_credit'),
            label: 'Credits',
            selected: isCredits,
            onTap: () => notifier.applyFilters(
              type: 'CREDIT',
              category: 'ALL',
              status: 'ALL',
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          _WalletFilterChip(
            key: const Key('wallet_filter_debit'),
            label: 'Debits',
            selected: isDebits,
            onTap: () => notifier.applyFilters(
              type: 'DEBIT',
              category: 'ALL',
              status: 'ALL',
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          _WalletFilterChip(
            key: const Key('wallet_filter_refund'),
            label: 'Refunds',
            selected: isRefunds,
            onTap: () => notifier.applyFilters(
              type: 'CREDIT',
              category: 'REFUND',
              status: 'ALL',
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          _WalletFilterChip(
            key: const Key('wallet_filter_reward'),
            label: 'Rewards',
            selected: isRewards,
            onTap: () => notifier.applyFilters(
              type: 'CREDIT',
              category: 'REWARD',
              status: 'ALL',
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          _WalletFilterChip(
            key: const Key('wallet_filter_pending'),
            label: 'Pending',
            selected: isPending,
            onTap: () => notifier.applyFilters(
              type: 'ALL',
              category: 'ALL',
              status: 'PENDING',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsBody(
    BuildContext context,
    WalletUiState walletState,
    ({
      List<WalletTransactionEntity> items,
      bool isLoading,
      bool isLoadingMore,
      bool hasMore,
      String filterType,
      String filterCategory,
      String filterStatus,
    }) txState,
  ) {
    if (walletState.isLoading && !walletState.hasInitialized) {
      return const Column(
        children: [
          ShimmerBox(height: 92),
          SizedBox(height: AppSpacing.sm),
          ShimmerBox(height: 92),
          SizedBox(height: AppSpacing.sm),
          ShimmerBox(height: 92),
        ],
      );
    }

    if (walletState.errorMessage != null && walletState.transactions.isEmpty) {
      return BuildoraErrorState(
        message: walletState.errorMessage!,
        onRetry: () =>
            ref.read(walletProvider.notifier).loadWallet(forceRefresh: true),
      );
    }

    if (walletState.transactions.isEmpty) {
      return BuildoraEmptyState(
        icon: Icons.account_balance_wallet_outlined,
        title: 'No Wallet Activity Yet',
        subtitle:
            'Add money with Razorpay or receive approved order refunds directly into your Buildora Cash ledger.',
        actionLabel: 'Add Money',
        onAction: () => context.push('${RouteNames.wallet}/topup'),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final tx in walletState.transactions.take(10)) ...[
          WalletTransactionTile(
            transaction: tx,
            isReconciling: walletState.reconcilingTxId == tx.id,
            onTap: () =>
                context.push('${RouteNames.wallet}/transactions/${tx.id}'),
            onReconcileTap: () async {
              final outcome = await ref
                  .read(walletProvider.notifier)
                  .reconcilePendingTopup(tx.id);
              if (!context.mounted || outcome == null) return;
              BuildoraFeedback.showSnackbar(
                context,
                message: outcome.verified
                    ? 'Top-up verified and credited to Buildora Cash.'
                    : outcome.message.isNotEmpty
                        ? outcome.message
                        : 'Still awaiting Razorpay confirmation.',
                tone: outcome.verified
                    ? BuildoraFeedbackTone.success
                    : BuildoraFeedbackTone.info,
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        const SizedBox(height: AppSpacing.sm),
        BuildoraButton(
          label: 'View Full Transaction Ledger',
          variant: BuildoraButtonVariant.outline,
          leadingIcon: Icons.history_rounded,
          onPressed: () => context.push('${RouteNames.wallet}/transactions'),
        ),
      ],
    );
  }

  String _formatSyncDate(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return DateFormat('dd MMM, hh:mm a').format(dt);
  }
}

class _WalletFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _WalletFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.brandBlue900,
      backgroundColor: AppColors.surfaceWhite,
      side: BorderSide(
        color: selected ? AppColors.brandBlue900 : AppColors.border,
      ),
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
    );
  }
}
