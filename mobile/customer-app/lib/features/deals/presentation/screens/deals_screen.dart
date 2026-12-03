import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../common/widgets/storefront_product_grid.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../checkout/presentation/providers/checkout_providers.dart';
import '../../../home/presentation/widgets/home_cms_sections.dart';
import '../../domain/entities/deal_entities.dart';
import '../providers/deals_providers.dart';

/// Deals & Offers Hub (`RouteNames.deals`) showcasing active backend coupons,
/// supplier promotions with membership eligibility checks, and discounted products.
class DealsScreen extends ConsumerStatefulWidget {
  const DealsScreen({super.key});

  @override
  ConsumerState<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends ConsumerState<DealsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(dealsProvider.notifier).loadDeals();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final dealsState = ref.watch(dealsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Deals & Offers'),
        actions: [
          IconButton(
            tooltip: 'Membership Perks',
            icon: const Icon(Icons.workspace_premium_outlined),
            onPressed: () => context.push(RouteNames.membership),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(dealsProvider.notifier).loadDeals(forceRefresh: true),
          child: _buildBody(context, dealsState),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, DealsState state) {
    if (state.isLoading && state.catalog.isEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: 4,
        itemBuilder: (_, __) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: ShimmerBox(height: 110, borderRadius: AppRadius.lgAll),
        ),
      );
    }

    if (state.errorMessage != null && state.catalog.isEmpty) {
      return BuildoraErrorState(
        message: state.errorMessage!,
        onRetry: () =>
            ref.read(dealsProvider.notifier).loadDeals(forceRefresh: true),
      );
    }

    final catalog = state.catalog;
    if (catalog.isEmpty) {
      return BuildoraEmptyState(
        icon: Icons.local_offer_outlined,
        title: 'No Active Deals Right Now',
        subtitle:
            'Check back soon for new coupon codes and site material offers.',
        actionLabel: 'Browse Catalog',
        onAction: () => context.go(RouteNames.home),
      );
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: ResponsiveContainer(
        maxWidth: 840,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (catalog.dealsContent.isNotEmpty) ...[
              HomeCmsDealBlocksSection(deals: catalog.dealsContent),
              const SizedBox(height: AppSpacing.lg),
            ],
            if (catalog.promotions.isNotEmpty) ...[
              Text(
                'Active Promotional Campaigns',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final promo in catalog.promotions) ...[
                _PromotionCard(
                  promo: promo,
                  onTap: () => context.push(RouteNames.dealDetail(promo.id)),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.lg),
            ],
            if (catalog.coupons.isNotEmpty) ...[
              Text(
                'Promo & Membership Coupons',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final coupon in catalog.coupons) ...[
                _CouponCard(
                  coupon: coupon,
                  onViewDetails: () =>
                      context.push(RouteNames.dealDetail(coupon.code)),
                  onCopy: () {
                    Clipboard.setData(ClipboardData(text: coupon.code));
                    BuildoraFeedback.showSnackbar(
                      context,
                      message: 'Coupon ${coupon.code} copied.',
                      tone: BuildoraFeedbackTone.info,
                    );
                  },
                  onApply: coupon.isEligible && !coupon.isExpired
                      ? () => _applyToCheckout(coupon.code)
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.lg),
            ],
            if (catalog.products.isNotEmpty) ...[
              Text(
                'Discounted Materials (${catalog.products.length})',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              StorefrontProductGrid(
                products: catalog.products,
                fallbackRoute: RouteNames.deals,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _applyToCheckout(String code) async {
    final res =
        await ref.read(dealsProvider.notifier).validateOffer(code: code);
    if (!mounted) return;
    if (!res.valid) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.reason ?? 'Offer cannot be applied right now.',
        tone: BuildoraFeedbackTone.error,
      );
      return;
    }

    await ref.read(checkoutProvider.notifier).applyCoupon(code);
    if (!mounted) return;
    BuildoraFeedback.showSnackbar(
      context,
      message: '$code validated & ready for checkout.',
      tone: BuildoraFeedbackTone.success,
    );
  }
}

class _PromotionCard extends StatelessWidget {
  final DealPromotion promo;
  final VoidCallback onTap;

  const _PromotionCard({required this.promo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.lgAll,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.brandOrange50, AppColors.surfaceWhite],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.brandOrange100),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: promo.discountBadge,
                  tone: StatusBadgeTone.orange,
                ),
                if (promo.minMembershipTier != null)
                  StatusBadge(
                    label: '${promo.minMembershipTier} EXCLUSIVE',
                    tone: promo.isEligible
                        ? StatusBadgeTone.success
                        : StatusBadgeTone.warning,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              promo.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            if (promo.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                promo.description,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    promo.endDate != null
                        ? 'Valid till ${DateFormat('dd MMM yyyy').format(promo.endDate!.toLocal())}'
                        : 'Limited Time Offer',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                const Text(
                  'View Offer →',
                  style: TextStyle(
                    color: AppColors.brandBlue700,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CouponCard extends StatelessWidget {
  final DealCoupon coupon;
  final VoidCallback onViewDetails;
  final VoidCallback onCopy;
  final VoidCallback? onApply;

  const _CouponCard({
    required this.coupon,
    required this.onViewDetails,
    required this.onCopy,
    this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: coupon.isEligible ? AppColors.border : AppColors.warningBorder,
        ),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brandBlue50,
                        borderRadius: AppRadius.smAll,
                        border: Border.all(color: AppColors.brandBlue500),
                      ),
                      child: Text(
                        coupon.code,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.brandBlue900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    StatusBadge(
                      label: coupon.discountBadge,
                      tone: StatusBadgeTone.success,
                    ),
                    if (coupon.minMembershipTier != null)
                      StatusBadge(
                        label: '${coupon.minMembershipTier}+',
                        tone: coupon.isEligible
                            ? StatusBadgeTone.info
                            : StatusBadgeTone.warning,
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copy code',
                icon: const Icon(Icons.copy_rounded, size: 18),
                onPressed: onCopy,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            coupon.title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          if (coupon.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              coupon.description,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
          if (!coupon.isEligible && coupon.eligibilityReason != null) ...[
            const SizedBox(height: 6),
            Text(
              coupon.eligibilityReason!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.brandOrange700,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton(
                onPressed: onViewDetails,
                child: const Text('Offer Terms & Validation'),
              ),
              if (onApply != null)
                FilledButton.tonal(
                  onPressed: onApply,
                  child: const Text('Validate & Apply'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
