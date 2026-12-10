import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_view.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../history/presentation/widgets/history_summary_card.dart';
import '../../domain/entities/earnings_entities.dart';
import '../providers/earnings_providers.dart';
import '../widgets/delivery_earning_tile.dart';
import '../widgets/earnings_overview_section.dart';
import '../widgets/masked_bank_account_card.dart';

/// Phase 11 Delivery Partner Earnings & Settlements Dashboard (`RoutePaths.earnings`).
class EarningsDashboardScreen extends ConsumerStatefulWidget {
  const EarningsDashboardScreen({super.key});

  @override
  ConsumerState<EarningsDashboardScreen> createState() =>
      _EarningsDashboardScreenState();
}

class _EarningsDashboardScreenState
    extends ConsumerState<EarningsDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(earningsControllerProvider.notifier).initialize();
    });
  }

  Future<void> _pickDateRange(
    BuildContext context,
    EarningsState state,
  ) async {
    final now = DateTime.now();
    final initialRange = (state.fromDate != null && state.toDate != null)
        ? DateTimeRange(start: state.fromDate!, end: state.toDate!)
        : null;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      initialDateRange: initialRange,
    );
    if (picked == null || !mounted) return;
    await ref
        .read(earningsControllerProvider.notifier)
        .setDateRange(picked.start, picked.end);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(earningsControllerProvider);
    final controller = ref.read(earningsControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);
    final summary = state.summary;

    return AppScaffold(
      appBar: AppHeader(
        title: 'Earnings & Settlements',
        actions: [
          IconButton(
            key: const Key('earnings_settlements_nav_btn'),
            tooltip: 'Settlement History',
            onPressed: () => context.push(RoutePaths.settlementHistory),
            icon: const Icon(Icons.receipt_long_outlined),
          ),
          IconButton(
            key: const Key('earnings_refresh_btn'),
            tooltip: 'Refresh Earnings',
            onPressed: state.isRefreshing ? null : () => controller.refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (!auth.isAuthenticated) {
            return const AppLoadingIndicator(
              message: 'Verifying partner credentials...',
            );
          }

          if (state.isLoading && summary == null) {
            return const _EarningsLoadingSkeleton();
          }

          if (summary == null) {
            return AppErrorView(
              title: 'Unable to Load Earnings',
              message: state.errorMessage ??
                  'Check your connection and retry loading financial records.',
              retryLabel: 'Retry',
              onRetry: () => controller.initialize(),
            );
          }

          return Column(
            children: [
              _SectionTabsBar(
                activeIndex: state.activeTabIndex,
                onSelected: controller.setTabIndex,
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => controller.refresh(),
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: ResponsivePadding(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (state.errorMessage != null) ...[
                            AppCard(
                              backgroundColor: AppColors.errorBg,
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              child: Text(
                                state.errorMessage!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: AppColors.error),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          if (summary.lastUpdatedAt != null)
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: AppSpacing.sm),
                              child: Text(
                                'Last synced: ${formatHistoryTimestamp(summary.lastUpdatedAt)}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: AppColors.textMuted),
                              ),
                            ),
                          if (state.activeTabIndex == 0)
                            ..._buildOverviewTab(context, state, controller)
                          else if (state.activeTabIndex == 1)
                            ..._buildDeliveriesTab(context, state, controller)
                          else if (state.activeTabIndex == 2)
                            ..._buildTransactionsTab(context, state)
                          else
                            ..._buildIncentivesTab(context, state),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildOverviewTab(
    BuildContext context,
    EarningsState state,
    EarningsController controller,
  ) {
    final summary = state.summary!;
    final wallet = state.wallet;
    final textTheme = Theme.of(context).textTheme;

    return [
      EarningsOverviewSection(
        summary: summary,
        onPeriodSelected: controller.setPeriod,
        onPickDateRange: () => _pickDateRange(context, state),
        onClearDateRange: () => controller.setDateRange(null, null),
      ),
      const SizedBox(height: AppSpacing.md),
      AppCard(
        key: const Key('earnings_wallet_card'),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Delivery Partner Wallet & Payouts',
              trailing: TextButton(
                key: const Key('earnings_view_settlements_btn'),
                onPressed: () => context.push(RoutePaths.settlementHistory),
                child: const Text('Settlements'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (wallet == null || !wallet.supported)
              Text(
                wallet?.unavailableReason ??
                    'Payouts and bank withdrawals will appear here once your first settlement cycle is processed.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              )
            else ...[
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  _StatMini(
                    label: 'Current Balance',
                    value: formatInr(
                      wallet.currentBalance,
                      currency: wallet.currency,
                    ),
                  ),
                  _StatMini(
                    label: 'Withdrawable',
                    value: formatInr(
                      wallet.availableBalance,
                      currency: wallet.currency,
                    ),
                  ),
                  _StatMini(
                    label: 'Pending Hold',
                    value: formatInr(
                      wallet.pendingBalance,
                      currency: wallet.currency,
                    ),
                  ),
                ],
              ),
            ],
            if (!summary.capabilities.withdrawalSupported &&
                !summary.capabilities.automaticSettlementSupported) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Text(
                  'Self-service withdrawals & automatic bank payouts are disabled until backend RazorpayX/settlement rails are activated.',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      MaskedBankAccountCard(
        bank: summary.bankAccount,
        onManageInKyc: () => context.push(RoutePaths.kyc),
      ),
    ];
  }

  List<Widget> _buildDeliveriesTab(
    BuildContext context,
    EarningsState state,
    EarningsController controller,
  ) {
    final feed = state.deliveryEarnings;
    if (feed == null || feed.items.isEmpty) {
      return [
        AppEmptyView(
          icon: Icons.local_shipping_outlined,
          title: 'No Eligible Delivery Records',
          message: feed?.unavailableReason ??
              'Completed deliveries belonging to your partner account will appear here.',
          actionLabel: 'Refresh',
          onAction: () => controller.refresh(),
        ),
      ];
    }

    return [
      ...feed.items.map(
        (item) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: DeliveryEarningTile(
            item: item,
            onOpenHistoryDetail: () => context.push(
              RoutePaths.historyDetailFor(item.vendorOrderId),
            ),
          ),
        ),
      ),
      if (state.isLoadingMoreDeliveries)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (feed.pagination.hasNextPage)
        Center(
          child: OutlinedButton(
            key: const Key('earnings_deliveries_load_more_btn'),
            onPressed: controller.loadMoreDeliveries,
            child: const Text('Load More Deliveries'),
          ),
        ),
    ];
  }

  List<Widget> _buildTransactionsTab(
    BuildContext context,
    EarningsState state,
  ) {
    final txns = state.transactions;
    if (txns == null || !txns.supported || txns.items.isEmpty) {
      return [
        AppEmptyView(
          icon: Icons.swap_horiz_rounded,
          title: 'Financial Ledger Unavailable',
          message: txns?.unavailableReason ??
              'Delivery Partner credit, debit, adjustment, and reversal entries will appear once enabled by backend.',
        ),
      ];
    }

    return txns.items
        .map(
          (tx) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tx.description,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            tx.type,
                            if (tx.reference != null) tx.reference!,
                            formatHistoryTimestamp(tx.createdAt),
                          ].join(' • '),
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatInr(tx.amount, currency: txns.currency),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: tx.type.toUpperCase() == 'DEBIT' ||
                                      tx.type.toUpperCase() == 'DEDUCTION'
                                  ? AppColors.error
                                  : AppColors.safetyGreenDark,
                            ),
                      ),
                      const SizedBox(height: 4),
                      AppStatusBadge(
                          label: tx.status, tone: AppStatusTone.info),
                    ],
                  ),
                ],
              ),
            ),
          ),
        )
        .toList();
  }

  List<Widget> _buildIncentivesTab(
    BuildContext context,
    EarningsState state,
  ) {
    final inc = state.incentives;
    if (inc == null || !inc.supported) {
      return [
        AppEmptyView(
          icon: Icons.emoji_events_outlined,
          title: 'Incentive Campaigns Unavailable',
          message: inc?.unavailableReason ??
              'Backend-configured performance bonuses and peak incentives are not enabled yet.',
        ),
      ];
    }

    if (inc.activeCampaigns.isEmpty && inc.completedIncentives.isEmpty) {
      return const [
        AppEmptyView(
          icon: Icons.emoji_events_outlined,
          title: 'No Active Incentives',
          message: 'No active or completed incentive campaigns right now.',
        ),
      ];
    }

    return [
      ...inc.activeCampaigns.map(
        (c) => _IncentiveCard(campaign: c, currency: inc.currency),
      ),
      ...inc.completedIncentives.map(
        (c) => _IncentiveCard(campaign: c, currency: inc.currency),
      ),
    ];
  }
}

class _SectionTabsBar extends StatelessWidget {
  final int activeIndex;
  final ValueChanged<int> onSelected;

  const _SectionTabsBar({
    required this.activeIndex,
    required this.onSelected,
  });

  static const _tabs = [
    'Overview',
    'Deliveries',
    'Transactions',
    'Incentives',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceWhite,
        border: Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(_tabs.length, (i) {
            final selected = activeIndex == i;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: Key('earnings_tab_${_tabs[i].toLowerCase()}'),
                label: Text(_tabs[i]),
                selected: selected,
                onSelected: (_) => onSelected(i),
                selectedColor: AppColors.brandBlue900,
                backgroundColor: AppColors.surfaceSubtle,
                labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: selected
                          ? AppColors.surfaceWhite
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  final String label;
  final String value;

  const _StatMini({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.textMuted,
              ),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
      ],
    );
  }
}

class _IncentiveCard extends StatelessWidget {
  final IncentiveCampaignEntity campaign;
  final String currency;

  const _IncentiveCard({
    required this.campaign,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    campaign.title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                AppStatusBadge(
                  label: formatInr(campaign.rewardAmount, currency: currency),
                  tone: AppStatusTone.success,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              campaign.description,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                AppStatusBadge(
                    label: campaign.status, tone: AppStatusTone.info),
                if (campaign.targetCount != null)
                  Text(
                    'Progress: ${campaign.currentCount ?? 0} / ${campaign.targetCount}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                if (campaign.paymentStatus != null)
                  Text(
                    'Payout: ${campaign.paymentStatus}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EarningsLoadingSkeleton extends StatelessWidget {
  const _EarningsLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return const SingleChildScrollView(
      child: ResponsivePadding(
        child: Column(
          children: [
            AppSkeletonBox(height: 92),
            SizedBox(height: AppSpacing.md),
            AppSkeletonBox(height: 150),
            SizedBox(height: AppSpacing.md),
            AppSkeletonBox(height: 140),
          ],
        ),
      ),
    );
  }
}
