import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/membership_entities.dart';
import '../providers/membership_providers.dart';
import '../widgets/membership_purchase_sheet.dart';

/// Main BUILDORA 60 Membership Hub (`RouteNames.membership`).
class MembershipScreen extends ConsumerStatefulWidget {
  const MembershipScreen({super.key});

  @override
  ConsumerState<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends ConsumerState<MembershipScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(membershipProvider.notifier).loadOverview();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final memState = ref.watch(membershipProvider);
    final auth = ref.watch(authFoundationProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('BUILDORA 60 Membership'),
        actions: [
          if (auth.isAuthenticated)
            IconButton(
              key: const Key('membership_history_btn'),
              tooltip: 'Membership History',
              icon: const Icon(Icons.receipt_long_outlined),
              onPressed: () => context.push(RouteNames.membershipHistory),
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref
              .read(membershipProvider.notifier)
              .loadOverview(forceRefresh: true),
          child: _buildBody(context, memState, auth.isAuthenticated),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    MembershipState memState,
    bool isAuthenticated,
  ) {
    if (memState.isLoading && memState.plans.isEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: 4,
        itemBuilder: (_, __) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: ShimmerBox(height: 120, borderRadius: AppRadius.lgAll),
        ),
      );
    }

    if (memState.errorMessage != null && memState.plans.isEmpty) {
      return BuildoraErrorState(
        message: memState.errorMessage!,
        onRetry: () => ref
            .read(membershipProvider.notifier)
            .loadOverview(forceRefresh: true),
      );
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: ResponsiveContainer(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusHeroCard(
              status: memState.status,
              isAuthenticated: isAuthenticated,
              reconcilingTxId: memState.reconcilingTxId,
              onReconcile: (txId) => ref
                  .read(membershipProvider.notifier)
                  .reconcileTransaction(txId),
              onLoginTap: () => context.push(
                '${RouteNames.login}?from=${Uri.encodeComponent(RouteNames.membership)}',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                ActionChip(
                  key: const Key('membership_compare_chip'),
                  avatar: const Icon(Icons.compare_arrows_rounded, size: 18),
                  label: const Text('Compare Plans'),
                  onPressed: () => context.push(RouteNames.membershipPlans),
                ),
                ActionChip(
                  key: const Key('membership_benefits_chip'),
                  avatar:
                      const Icon(Icons.workspace_premium_outlined, size: 18),
                  label: Text('All Benefits (${memState.benefits.length})'),
                  onPressed: () => context.push(RouteNames.membershipBenefits),
                ),
                if (isAuthenticated)
                  ActionChip(
                    key: const Key('membership_history_chip'),
                    avatar: const Icon(Icons.history_rounded, size: 18),
                    label: const Text('Payment History'),
                    onPressed: () => context.push(RouteNames.membershipHistory),
                  ),
              ],
            ),
            if (memState.status.announcements.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Member Announcements',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final msg in memState.status.announcements)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.brandOrange50,
                      borderRadius: AppRadius.mdAll,
                      border: Border.all(color: AppColors.brandOrange100),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.campaign_outlined,
                            color: AppColors.brandOrange600, size: 18),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            msg,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: AppSpacing.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Membership Plans',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                TextButton(
                  onPressed: () => context.push(RouteNames.membershipPlans),
                  child: const Text('Side-by-Side'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (memState.plans.isEmpty)
              const BuildoraEmptyState(
                icon: Icons.card_membership_outlined,
                title: 'No Active Plans',
                subtitle:
                    'Check back soon for new BUILDORA 60 membership tiers.',
              )
            else
              for (final plan in memState.plans) ...[
                _PlanCard(
                  plan: plan,
                  currentStatus: memState.status,
                  isAuthenticated: isAuthenticated,
                  onAction: (action) {
                    if (!isAuthenticated) {
                      context.push(
                        '${RouteNames.login}?from=${Uri.encodeComponent(RouteNames.membership)}',
                      );
                      return;
                    }
                    MembershipPurchaseSheet.show(
                      context,
                      plan: plan,
                      action: action,
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),
              ],
          ],
        ),
      ),
    );
  }
}

class _StatusHeroCard extends StatelessWidget {
  final MembershipStatusSummary status;
  final bool isAuthenticated;
  final String? reconcilingTxId;
  final ValueChanged<String> onReconcile;
  final VoidCallback onLoginTap;

  const _StatusHeroCard({
    required this.status,
    required this.isAuthenticated,
    required this.reconcilingTxId,
    required this.onReconcile,
    required this.onLoginTap,
  });

  @override
  Widget build(BuildContext context) {
    final currencyFmt = DateFormat('dd MMM yyyy');
    final isActive = status.isActive;
    final isExpired = status.isExpired;
    final isSuspended = status.isSuspended;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isActive
              ? const [AppColors.brandBlue900, AppColors.brandBlue700]
              : const [AppColors.brandBlue950, AppColors.brandBlue900],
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.workspace_premium_rounded,
                        color: AppColors.brandOrange500, size: 24),
                    SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'BUILDORA 60 PRO',
                        style: TextStyle(
                          color: AppColors.surfaceWhite,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              StatusBadge.fromStatus(
                isAuthenticated ? status.status : 'GUEST',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            !isAuthenticated
                ? 'Unlock Trade Cashback & Priority Site Delivery'
                : isActive
                    ? (status.planName ?? status.planCode ?? 'Active Member')
                    : isExpired
                        ? '${status.planName ?? 'Membership'} Expired'
                        : isSuspended
                            ? 'Membership Suspended'
                            : 'No Active Membership',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.surfaceWhite,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            !isAuthenticated
                ? 'Browse Silver, Gold & Diamond plans below or sign in to activate membership on your account.'
                : isActive && status.expiresAt != null
                    ? 'Valid until ${currencyFmt.format(status.expiresAt!.toLocal())} • ${status.daysRemaining} days left'
                    : isExpired
                        ? 'Renew your plan below to restore cashback, free delivery, and member-only offers.'
                        : isSuspended
                            ? 'Please contact BUILDORA support regarding your membership status.'
                            : 'Choose Silver, Gold, or Diamond below for zero minimum-fee perks and contractor rewards.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.brandBlue100,
                ),
          ),
          if (!isAuthenticated) ...[
            const SizedBox(height: AppSpacing.md),
            BuildoraPrimaryButton(
              label: 'Sign In to Manage Membership',
              onPressed: onLoginTap,
            ),
          ] else if (status.pendingTransactionId != null) ...[
            const SizedBox(height: AppSpacing.md),
            BuildoraOutlinedButton(
              label: reconcilingTxId == status.pendingTransactionId
                  ? 'Checking Payment...'
                  : 'Verify Pending Payment',
              onPressed: reconcilingTxId != null
                  ? null
                  : () => onReconcile(status.pendingTransactionId!),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final MembershipPlan plan;
  final MembershipStatusSummary currentStatus;
  final bool isAuthenticated;
  final ValueChanged<String> onAction;

  const _PlanCard({
    required this.plan,
    required this.currentStatus,
    required this.isAuthenticated,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final isCurrent = currentStatus.isActive &&
        currentStatus.planCode?.toUpperCase() == plan.code.toUpperCase();
    final action = plan.recommendedAction;

    final inr = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: isCurrent
              ? AppColors.brandBlue700
              : plan.isPopular
                  ? AppColors.brandOrange500
                  : AppColors.border,
          width: isCurrent || plan.isPopular ? 1.5 : 1,
        ),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    if (plan.tagline.isNotEmpty)
                      Text(
                        plan.tagline,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                  ],
                ),
              ),
              if (isCurrent)
                const StatusBadge(
                  label: 'CURRENT PLAN',
                  tone: StatusBadgeTone.success,
                )
              else if (plan.isPopular)
                const StatusBadge(
                  label: 'POPULAR',
                  tone: StatusBadgeTone.orange,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: AppSpacing.sm,
            children: [
              Text(
                inr.format(action == 'UPGRADE' || action == 'RENEWAL'
                    ? plan.effectivePayableAmount
                    : plan.price),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: AppColors.brandBlue900,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              Text(
                '/ ${plan.validityDays} days',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
              if (plan.renewalPrice < plan.price)
                Text(
                  'Renewal ${inr.format(plan.renewalPrice)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.actionGreen,
                        fontWeight: FontWeight.w600,
                      ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          for (final b in plan.benefits)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_circle_rounded,
                      size: 16, color: AppColors.actionGreen),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      b,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          if (!isAuthenticated)
            BuildoraPrimaryButton(
              key: Key('plan_join_${plan.code}'),
              label: 'Join ${plan.name}',
              onPressed: () => onAction('PURCHASE'),
            )
          else if (action != null)
            BuildoraPrimaryButton(
              key: Key('plan_action_${plan.code}'),
              label: _ctaLabel(action, plan),
              onPressed: () => onAction(action),
            )
          else if (plan.ineligibleReason != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.surfaceSubtle,
                borderRadius: AppRadius.mdAll,
              ),
              child: Text(
                plan.ineligibleReason!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  String _ctaLabel(String action, MembershipPlan plan) {
    final inr = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );
    switch (action.toUpperCase()) {
      case 'UPGRADE':
        return 'Upgrade to ${plan.name} • ${inr.format(plan.effectivePayableAmount)}';
      case 'RENEWAL':
        return 'Renew ${plan.name} • ${inr.format(plan.renewalPrice)}';
      default:
        return 'Join ${plan.name} • ${inr.format(plan.price)}';
    }
  }
}
