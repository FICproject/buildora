import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/membership_entities.dart';
import '../providers/membership_providers.dart';
import '../widgets/membership_purchase_sheet.dart';

/// Side-by-side / scrollable tier comparison table (`RouteNames.membershipPlans`).
class MembershipPlansComparisonScreen extends ConsumerStatefulWidget {
  const MembershipPlansComparisonScreen({super.key});

  @override
  ConsumerState<MembershipPlansComparisonScreen> createState() =>
      _MembershipPlansComparisonScreenState();
}

class _MembershipPlansComparisonScreenState
    extends ConsumerState<MembershipPlansComparisonScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(membershipPlansProvider).isEmpty) {
        ref.read(membershipProvider.notifier).loadOverview();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final memState = ref.watch(membershipProvider);
    final plans = memState.plans;
    final isAuthenticated = ref.watch(authFoundationProvider).isAuthenticated;

    return Scaffold(
      appBar: AppBar(title: const Text('Compare Membership Plans')),
      body: SafeArea(
        child: plans.isEmpty
            ? memState.isLoading
                ? const Center(child: CircularProgressIndicator())
                : BuildoraEmptyState(
                    icon: Icons.compare_arrows_rounded,
                    title: 'No Plans Available',
                    subtitle: memState.errorMessage ??
                        'Configured membership plans will appear here.',
                    actionLabel: 'Reload',
                    onAction: () => ref
                        .read(membershipProvider.notifier)
                        .loadOverview(forceRefresh: true),
                  )
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: ResponsiveContainer(
                  maxWidth: 840,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tier Feature Matrix',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'All prices, cashback percentages, and validity durations are loaded dynamically from BUILDORA 60 platform configuration.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: _ComparisonMatrix(plans: plans),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      for (final plan in plans) ...[
                        _ActionSummaryTile(
                          plan: plan,
                          isAuthenticated: isAuthenticated,
                          onTap: (action) {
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
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _ComparisonMatrix extends StatelessWidget {
  final List<MembershipPlan> plans;

  const _ComparisonMatrix({required this.plans});

  @override
  Widget build(BuildContext context) {
    final inr = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(AppColors.brandBlue50),
        columns: [
          const DataColumn(label: Text('Feature')),
          for (final p in plans)
            DataColumn(
              label: Text(
                p.name.replaceFirst('Buildora ', ''),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandBlue900,
                ),
              ),
            ),
        ],
        rows: [
          _buildRow(
            'Join Price',
            plans.map((p) => inr.format(p.price)).toList(),
          ),
          _buildRow(
            'Renewal Price',
            plans.map((p) => inr.format(p.renewalPrice)).toList(),
          ),
          _buildRow(
            'Validity',
            plans.map((p) => '${p.validityDays} Days').toList(),
          ),
          _buildRow(
            'Cashback Reward',
            plans.map((p) => '${p.cashbackPercent}%').toList(),
          ),
          _buildRow(
            'Free Delivery Min.',
            plans
                .map((p) => p.freeDeliveryMinOrder <= 0
                    ? 'No Minimum'
                    : inr.format(p.freeDeliveryMinOrder))
                .toList(),
          ),
          _buildRow(
            'Priority Dispatch',
            plans
                .map((p) => p.priorityDispatch ? 'Included' : 'Standard')
                .toList(),
          ),
        ],
      ),
    );
  }

  DataRow _buildRow(String label, List<String> values) {
    return DataRow(
      cells: [
        DataCell(
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        for (final v in values) DataCell(Text(v)),
      ],
    );
  }
}

class _ActionSummaryTile extends StatelessWidget {
  final MembershipPlan plan;
  final bool isAuthenticated;
  final ValueChanged<String> onTap;

  const _ActionSummaryTile({
    required this.plan,
    required this.isAuthenticated,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final action = plan.recommendedAction;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.name,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  '${plan.validityDays} days • ${plan.cashbackPercent}% cashback',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (!isAuthenticated || action != null)
            BuildoraPrimaryButton(
              fullWidth: false,
              label: !isAuthenticated
                  ? 'Join ₹${plan.price.round()}'
                  : '${action!.toUpperCase()} ₹${plan.effectivePayableAmount.round()}',
              onPressed: () => onTap(action ?? 'PURCHASE'),
            )
          else
            const Text(
              'Active',
              style: TextStyle(
                color: AppColors.actionGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}
