import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../providers/membership_providers.dart';

/// Displays configured Membership Benefits & restriction notes (`RouteNames.membershipBenefits`).
class MembershipBenefitsScreen extends ConsumerStatefulWidget {
  const MembershipBenefitsScreen({super.key});

  @override
  ConsumerState<MembershipBenefitsScreen> createState() =>
      _MembershipBenefitsScreenState();
}

class _MembershipBenefitsScreenState
    extends ConsumerState<MembershipBenefitsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(membershipBenefitsProvider).isEmpty) {
        ref.read(membershipProvider.notifier).loadOverview();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final memState = ref.watch(membershipProvider);
    final benefits = memState.benefits;
    final activeTier =
        memState.status.isActive ? memState.status.planCode : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Membership Benefits')),
      body: SafeArea(
        child: benefits.isEmpty
            ? memState.isLoading
                ? const Center(child: CircularProgressIndicator())
                : BuildoraEmptyState(
                    icon: Icons.workspace_premium_outlined,
                    title: 'No Benefits Listed',
                    subtitle: memState.errorMessage ??
                        'Membership perks will appear once configured.',
                    actionLabel: 'Back to Membership',
                    onAction: () => context.go(RouteNames.membership),
                  )
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: ResponsiveContainer(
                  maxWidth: 720,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (activeTier != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.successBg,
                            borderRadius: AppRadius.lgAll,
                            border: Border.all(
                              color: AppColors.success.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            'Your ${memState.status.planName ?? activeTier} unlocks highlighted tier benefits automatically on eligible orders.',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                          ),
                        ),
                      for (final b in benefits) ...[
                        _BenefitCard(
                          title: b.title,
                          description: b.description,
                          category: b.category,
                          tiers: b.appliesToTiers,
                          restriction: b.restrictionNote,
                          isUnlocked: activeTier != null &&
                              b.appliesToTiers.contains(activeTier),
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

class _BenefitCard extends StatelessWidget {
  final String title;
  final String description;
  final String category;
  final List<String> tiers;
  final String? restriction;
  final bool isUnlocked;

  const _BenefitCard({
    required this.title,
    required this.description,
    required this.category,
    required this.tiers,
    required this.restriction,
    required this.isUnlocked,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: isUnlocked ? AppColors.actionGreen : AppColors.border,
        ),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              if (isUnlocked)
                const StatusBadge(
                  label: 'UNLOCKED',
                  tone: StatusBadgeTone.success,
                )
              else
                StatusBadge(
                  label: category,
                  tone: StatusBadgeTone.info,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in tiers)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(t, style: const TextStyle(fontSize: 11)),
                ),
            ],
          ),
          if (restriction != null && restriction!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Note: $restriction',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}
