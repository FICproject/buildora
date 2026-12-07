import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/bulk_pricing_sheet.dart';
import '../../../../common/widgets/product_card.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../cart/presentation/providers/product_card_actions.dart';
import '../../../cart/presentation/widgets/cart_quantity_selector.dart';
import '../../../compare/presentation/providers/compare_provider.dart';
import '../../../home/presentation/widgets/home_top_bar.dart';
import '../../../search/domain/entities/search_entities.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';
import '../../../wishlist/presentation/widgets/animated_wishlist_button.dart';
import '../../domain/entities/product_entities.dart';
import '../providers/product_providers.dart';
import 'sanitized_rich_text_view.dart';

/// Displays Breadcrumbs, Brand link, complete Product Name, verified Rating,
/// Selling Price + MRP + Discount + GST note, Availability & Vendor Dispatch info.
class ProductHeaderAndPricingSection extends ConsumerWidget {
  final ProductDetailsViewState state;
  final String deliveryPincode;
  final String deliveryCity;

  const ProductHeaderAndPricingSection({
    super.key,
    required this.state,
    required this.deliveryPincode,
    required this.deliveryCity,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prod = state.product!;
    final price = state.effectivePrice;
    final mrp = state.effectiveMrp;
    final discount = state.effectiveDiscount;
    final status = state.availabilityStatus;
    final perUnitPts = state.effectiveRewardPointsPerUnit;
    final cartQty = ref.watch(
      cartProvider.select((c) => c.quantityFor(prod.id, state.selectedVariant?.id)),
    );
    final rewardPreviewQty = cartQty > 0 ? cartQty : state.effectiveMinOrderQty;
    final totalRewardPoints = perUnitPts * rewardPreviewQty;
    final shell = ref.watch(appShellProvider);
    final compareItems = ref.watch(compareProvider);
    final isInCompare = compareItems.any((e) => e.id == prod.id);
    final activeCity =
        shell.city.isNotEmpty ? shell.city : deliveryCity;
    final activePin =
        shell.pincode.isNotEmpty ? shell.pincode : deliveryPincode;
    final freeThreshold = shell.freeDeliveryThreshold;

    String formatDeliverySpeedEta() {
      if (!shell.isServiceable) return 'Delivery time calculated at checkout';
      final speeds =
          prod.deliverySpeedAvailable.map((e) => e.toUpperCase()).toList();
      final mins = shell.etaMinutes > 0 ? shell.etaMinutes : 60;
      if (speeds.contains('ASAP_60')) return '$mins Mins';
      if (speeds.contains('EXPRESS_90')) return '90 Mins';
      if (speeds.contains('SCHEDULED')) return 'Scheduled Delivery';
      if (speeds.contains('NEXT_DAY')) return 'Tomorrow';
      if (speeds.contains('STANDARD')) return '2-3 Days';
      return '$mins Mins';
    }

    final deliverySpeedEta = formatDeliverySpeedEta();
    final paymentEligibilityText = !shell.isServiceable
        ? 'Payment options at checkout'
        : (shell.codEnabled &&
                (shell.codMaxOrderValue <= 0 || price <= shell.codMaxOrderValue))
            ? 'Pay on Delivery'
            : 'Online Payment (UPI / Card)';

    final deliveryEta = shell.isServiceable
        ? (shell.etaText.isNotEmpty
            ? shell.etaText
            : 'Direct from verified supplier stock')
        : (shell.deliveryMessage.isNotEmpty
            ? shell.deliveryMessage
            : 'Check pincode serviceability');

    BulkPricingTier? activeBulkTier;
    if (cartQty > 0 && prod.bulkPricing.isNotEmpty) {
      final sortedTiers = List<BulkPricingTier>.from(prod.bulkPricing)
        ..sort((a, b) => a.minQuantity.compareTo(b.minQuantity));
      for (final tier in sortedTiers) {
        if (cartQty >= tier.minQuantity) {
          activeBulkTier = tier;
        }
      }
    }

    final (String availLabel, StatusBadgeTone availTone) = switch (status) {
      ProductAvailabilityStatus.inStock => (
          'In Stock',
          StatusBadgeTone.success
        ),
      ProductAvailabilityStatus.lowStock => (
          'Low Stock (${state.effectiveAvailableStock} left)',
          StatusBadgeTone.warning
        ),
      ProductAvailabilityStatus.outOfStock => (
          'Out of Stock',
          StatusBadgeTone.error
        ),
      ProductAvailabilityStatus.unavailable => (
          'Selected Option Unavailable',
          StatusBadgeTone.error
        ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (prod.childCategoryName.isNotEmpty) ...[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 2,
            children: [
              InkWell(
                onTap: () => context.push(
                  Uri(
                    path:
                        '/categories/${Uri.encodeComponent(prod.childCategorySlug)}',
                  ).toString(),
                ),
                child: Text(
                  prod.childCategoryName,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.brandBlue700,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              if (prod.productTypeName.isNotEmpty &&
                  prod.productTypeName.toLowerCase() !=
                      prod.childCategoryName.toLowerCase()) ...[
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: AppColors.textMuted,
                ),
                Text(
                  prod.productTypeName,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        Row(
          children: [
            if (prod.brand.isNotEmpty)
              InkWell(
                onTap: () {
                  if (prod.brandSlug.trim().isNotEmpty) {
                    context.push(
                      '/brands/${Uri.encodeComponent(prod.brandSlug.trim())}',
                    );
                    return;
                  }
                  context.push(
                    Uri(
                      path: '/products',
                      queryParameters: {
                        'brand': prod.brand,
                        'name': prod.brand,
                      },
                    ).toString(),
                  );
                },
                child: Text(
                  prod.brand.toUpperCase(),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.brandBlue800,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                      ),
                ),
              ),
            const Spacer(),
            if (prod.rating != null && prod.rating! > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 14,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      prod.rating!.toStringAsFixed(1),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    if (prod.reviewCount > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        '(${prod.reviewCount})',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          prod.name,
          key: const Key('pdp_product_name'),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
                height: 1.2,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : BuildoraMotion.fast,
          child: Wrap(
            key: ValueKey<String>('${price}_${mrp}_$discount'),
            spacing: AppSpacing.sm,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                AppConstants.formatInr(price),
                key: const Key('pdp_selling_price'),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                    ),
              ),
              if (mrp > price)
                Text(
                  AppConstants.formatInr(mrp),
                  key: const Key('pdp_mrp_price'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.textMuted,
                        decoration: TextDecoration.lineThrough,
                      ),
                ),
              if (discount > 0)
                StatusBadge(
                  label: '$discount% OFF',
                  tone: StatusBadgeTone.success,
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          prod.gstRate != null && prod.gstRate! > 0
              ? 'Incl. of ${prod.gstRate!.round()}% GST${prod.unit.isNotEmpty ? ' • Per ${prod.unit}' : ''}'
              : 'Incl. of applicable taxes${prod.unit.isNotEmpty ? ' • Per ${prod.unit}' : ''}',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
        if (prod.bulkPricing.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          BulkPriceTriggerChip(
            productName: prod.name,
            basePrice: price,
            unit: prod.unit,
            tiers: prod.bulkPricing,
          ),
        ],
        if (activeBulkTier != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Container(
            key: const Key('pdp_bulk_discount_applied_banner'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.successBg,
              borderRadius: AppRadius.smAll,
              border: Border.all(
                color: AppColors.actionGreen.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.discount_outlined,
                  size: 16,
                  color: AppColors.actionGreen,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Bulk Discount Applied: ${activeBulkTier.discountPercentage.round()}% off (${AppConstants.formatInr(activeBulkTier.unitPrice)} / ${prod.unit.isNotEmpty ? prod.unit : 'unit'})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.actionGreen,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Container(
          key: const Key('pdp_delivery_info_bar'),
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Wrap(
            spacing: AppSpacing.md,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00897B),
                      borderRadius: AppRadius.smAll,
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.local_shipping_outlined,
                          size: 12,
                          color: Colors.white,
                        ),
                        SizedBox(width: 3),
                        Text(
                          'Free Delivery',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'on ${AppConstants.formatInr(freeThreshold)}+',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: AppColors.textBody,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      deliverySpeedEta,
                      key: const Key('pdp_speed_eta_text'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.payments_outlined,
                    size: 14,
                    color: AppColors.brandBlue800,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      paymentEligibilityText,
                      key: const Key('pdp_payment_mode_text'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandBlue900,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const Key('pdp_compare_specs_btn'),
              onPressed: () {
                if (isInCompare) {
                  context.push(RouteNames.compare);
                  return;
                }
                final res = ref.read(compareProvider.notifier).addItem(
                      CompareProductItem.fromProductDetail(
                        prod,
                        selectedVariant: state.selectedVariant,
                      ),
                    );
                BuildoraFeedback.showSnackbar(
                  context,
                  message: res.message,
                  tone: res.success
                      ? BuildoraFeedbackTone.success
                      : BuildoraFeedbackTone.info,
                );
                if (res.success && compareItems.isNotEmpty) {
                  context.push(RouteNames.compare);
                }
              },
              icon: Icon(
                isInCompare
                    ? Icons.compare_arrows_rounded
                    : Icons.add_chart_rounded,
                size: 16,
              ),
              label: Text(
                isInCompare
                    ? 'Compare Now (${compareItems.length})'
                    : 'Compare Specs',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: const Size(0, 32),
                side: BorderSide(
                  color: isInCompare
                      ? AppColors.brandBlue700
                      : AppColors.borderStrong,
                ),
                foregroundColor: isInCompare
                    ? AppColors.brandBlue800
                    : AppColors.textPrimary,
              ),
            ),
            if (state.effectiveMinOrderQty > 1)
              StatusBadge(
                label:
                    'MOQ: ${state.effectiveMinOrderQty} ${prod.unit.isNotEmpty ? prod.unit : 'units'}',
                tone: StatusBadgeTone.neutral,
              ),
            if (cartQty > 0 &&
                state.effectiveAvailableStock > 0 &&
                cartQty >= state.effectiveAvailableStock)
              StatusBadge(
                label: 'Max Stock (${state.effectiveAvailableStock}) Reached',
                tone: StatusBadgeTone.warning,
              ),
          ],
        ),
        if (perUnitPts > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            key: const Key('pdp_reward_points_banner'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: AppRadius.smAll,
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.stars_rounded,
                  size: 18,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rewardPreviewQty > 1
                            ? 'Earn $totalRewardPoints Reward Points ($perUnitPts pts × $rewardPreviewQty)'
                            : 'Earn $perUnitPts Reward Points per unit',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF92400E),
                            ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Credited to Wallet 3 days after successful delivery',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: const Color(0xFFB45309),
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  StatusBadge(label: availLabel, tone: availTone),
                  if (prod.isAsap60 &&
                      status != ProductAvailabilityStatus.outOfStock)
                    const StatusBadge(
                      label: '60-Min Express Dispatch',
                      tone: StatusBadgeTone.info,
                      icon: Icons.bolt_rounded,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Icon(
                    shell.isServiceable
                        ? Icons.location_on_outlined
                        : Icons.location_off_outlined,
                    size: 16,
                    color: shell.isServiceable
                        ? AppColors.brandBlue700
                        : AppColors.error,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Delivering to $activeCity ($activePin) — $deliveryEta',
                      key: const Key('pdp_delivery_location_text'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: shell.isServiceable
                                ? AppColors.textSecondary
                                : AppColors.error,
                          ),
                    ),
                  ),
                  TextButton(
                    key: const Key('pdp_change_location_btn'),
                    onPressed: () => showBuildoraLocationSelector(context, ref),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      minimumSize: const Size(44, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Change',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (prod.vendorName.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Icon(
                      prod.vendorVerified
                          ? Icons.verified_outlined
                          : Icons.store_outlined,
                      size: 16,
                      color: prod.vendorVerified
                          ? AppColors.success
                          : AppColors.brandBlue700,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Sold & dispatched by ${prod.vendorName}${prod.vendorCity.isNotEmpty ? ' (${prod.vendorCity})' : ''}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Vendor-configured Highlights card (strictly omitted when empty).
class ProductHighlightsSection extends StatelessWidget {
  final List<String> highlights;
  const ProductHighlightsSection({super.key, required this.highlights});

  @override
  Widget build(BuildContext context) {
    if (highlights.isEmpty) return const SizedBox.shrink();
    return _SectionCard(
      key: const Key('pdp_highlights_section'),
      icon: Icons.auto_awesome_outlined,
      title: 'Product Highlights',
      child: Column(
        children: highlights.map((item) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 18,
                  color: AppColors.success,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    item,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textBody,
                        ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Sanitized Description, Applications, Installation Tips & Safety Instructions card.
class ProductDescriptionSection extends StatelessWidget {
  final ProductDetail product;
  const ProductDescriptionSection({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      key: const Key('pdp_description_section'),
      icon: Icons.description_outlined,
      title: 'Product Description',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (product.shortDescription.isNotEmpty) ...[
            Text(
              product.shortDescription,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          SanitizedRichTextView(
            html: product.descriptionHtml,
            plainText: product.description,
          ),
          if (product.applications.isNotEmpty) ...[
            const Divider(height: AppSpacing.xl, color: AppColors.border),
            Text(
              'APPLICATIONS & SITE USAGE',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: product.applications
                  .map(
                    (app) => Chip(
                      label: Text(app),
                      backgroundColor: AppColors.brandBlue50,
                      side: const BorderSide(color: AppColors.brandBlue100),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                  .toList(),
            ),
          ],
          if (product.installationTips.isNotEmpty) ...[
            const Divider(height: AppSpacing.xl, color: AppColors.border),
            Text(
              'INSTALLATION & HANDLING',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final tip in product.installationTips)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('•  $tip',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
          if (product.safetyInstructions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppColors.warningBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Safety & Handling Notes',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.brandOrange700,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 4),
                  for (final note in product.safetyInstructions)
                    Text('•  $note',
                        style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Structured Specifications table (deduplicated, empty fields hidden).
class ProductSpecificationsSection extends StatelessWidget {
  final List<ProductSpecEntry> specifications;
  const ProductSpecificationsSection({super.key, required this.specifications});

  @override
  Widget build(BuildContext context) {
    if (specifications.isEmpty) return const SizedBox.shrink();
    return _SectionCard(
      key: const Key('pdp_specifications_section'),
      icon: Icons.tune_rounded,
      title: 'Specifications',
      child: Column(
        children: [
          for (var i = 0; i < specifications.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: i.isEven ? AppColors.scaffoldBg : AppColors.surfaceWhite,
                borderRadius: AppRadius.smAll,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      specifications[i].label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    flex: 6,
                    child: Text(
                      specifications[i].value,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Expandable FAQ accordion section (strictly hidden when no FAQs exist).
class ProductFaqsAccordionSection extends StatelessWidget {
  final List<ProductFaqItem> faqs;
  const ProductFaqsAccordionSection({super.key, required this.faqs});

  @override
  Widget build(BuildContext context) {
    if (faqs.isEmpty) return const SizedBox.shrink();
    return _SectionCard(
      key: const Key('pdp_faqs_section'),
      icon: Icons.help_outline_rounded,
      title: 'Frequently Asked Questions',
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: AppColors.border),
        child: Column(
          children: faqs.map((faq) {
            return ExpansionTile(
              key: Key('pdp_faq_${faq.id}'),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: AppSpacing.sm),
              title: Text(
                faq.question,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
              ),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    faq.answer,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

/// Return & Exchange Policy section preserving mandatory BUILDORA consumer rights.
class ProductReturnPolicySection extends StatelessWidget {
  final ProductDetail product;
  const ProductReturnPolicySection({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final policy = product.returnExchangePolicy;
    return _SectionCard(
      key: const Key('pdp_return_policy_section'),
      icon: Icons.assignment_return_outlined,
      title: 'Return & Exchange Policy',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (policy != null) ...[
            StatusBadge(
              label: policy.policyLabel,
              tone: policy.allowsReturn || policy.allowsExchange
                  ? StatusBadgeTone.info
                  : StatusBadgeTone.neutral,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (policy.allowsReturn && policy.returnWindowDays != null)
              _policyDetailRow(
                context,
                title: 'Return Window: ${policy.returnWindowDays} Days',
                body: policy.returnEligibilityConditions,
              ),
            if (policy.allowsExchange && policy.exchangeWindowDays != null)
              _policyDetailRow(
                context,
                title: 'Exchange Window: ${policy.exchangeWindowDays} Days',
                body: policy.exchangeEligibilityConditions,
              ),
            if (policy.acceptedReasons.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Accepted Reasons: ${policy.acceptedReasons.join(', ')}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textBody,
                    ),
              ),
            ],
            if (policy.productConditionRequirements.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Condition: ${policy.productConditionRequirements}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (policy.packagingRequirements.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Packaging: ${policy.packagingRequirements}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (policy.additionalInstructions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Instructions: ${policy.additionalInstructions}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ] else if (product.returnPolicyText.isNotEmpty) ...[
            Text(
              product.returnPolicyText,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ] else ...[
            Text(
              'Standard BUILDORA inspection & delivery-time verification applies.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('pdp_policy_orders_link'),
              onPressed: () => context.go(RouteNames.orders),
              icon: const Icon(Icons.receipt_long_outlined, size: 16),
              label: const Text('Go to My Orders →'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.brandBlue50,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: AppColors.brandBlue100),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: 18,
                  color: AppColors.brandBlue700,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    policy?.platformMandatoryNote ??
                        ProductReturnPolicyInfo.defaultPlatformMandatoryNote,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.brandBlue900,
                          height: 1.4,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _policyDetailRow(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
          ),
          if (body.isNotEmpty)
            Text(
              body,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
        ],
      ),
    );
  }
}

/// Horizontal Related Products carousel backed cleanly by active category products.
class RelatedProductsHorizontalSection extends ConsumerWidget {
  final String categoryName;
  final String categorySlug;
  final List<CatalogProductItem> products;
  final bool isLoading;

  const RelatedProductsHorizontalSection({
    super.key,
    required this.categoryName,
    this.categorySlug = '',
    required this.products,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isLoading && products.isEmpty) return const SizedBox.shrink();

    final cartState = ref.watch(cartProvider);
    final wishlistState = ref.watch(wishlistProvider);
    final freeThreshold =
        ref.watch(appShellProvider.select((s) => s.freeDeliveryThreshold));

    return Column(
      key: const Key('pdp_related_products_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Related Materials${categoryName.isNotEmpty ? ' in $categoryName' : ''}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                    ),
              ),
            ),
            TextButton(
              key: const Key('pdp_related_view_all_btn'),
              onPressed: () {
                if (categorySlug.trim().isNotEmpty) {
                  context.push(
                    '/categories/${Uri.encodeComponent(categorySlug.trim())}',
                  );
                } else {
                  context.push(RouteNames.productListing);
                }
              },
              child: const Text('View All →'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 334,
          child: isLoading && products.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: products.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, idx) {
                    final p = products[idx];
                    final variantId = p.defaultVariantId;
                    final cartQty = p.hasMultipleVariants
                        ? cartState.totalQuantityForProduct(p.id)
                        : cartState.quantityFor(p.id, variantId);
                    final isCartLoading = cartState.isLineBusy(p.id, variantId);
                    final effectiveStock = p.isEffectivelyOutOfStock
                        ? 0
                        : p.availableStock.clamp(1, 99999);

                    return SizedBox(
                      width: 176,
                      child: BuildoraProductCard(
                        key: Key('pdp_related_card_${p.id}'),
                        name: p.name,
                        brand: p.brand.isNotEmpty ? p.brand : null,
                        imageUrl: p.imageUrl,
                        imageUrls: p.imageUrls,
                        sellingPrice: p.price,
                        mrp: p.mrp,
                        unit: p.unit.isNotEmpty ? p.unit : 'unit',
                        availableStock: effectiveStock,
                        isAsap60: p.isAsap60,
                        rating: p.rating,
                        isWishlisted: wishlistState.contains(p.id),
                        isWishlistLoading: wishlistState.isPending(p.id),
                        hasWishlistError: wishlistState.hasError(p.id),
                        cartQuantity: cartQty,
                        isCartLoading: isCartLoading,
                        minOrderQuantity: p.moq,
                        maxOrderQuantity: p.maxOrderQuantity,
                        hasMultipleVariants: p.hasMultipleVariants,
                        variantCount: p.variantCount,
                        rewardPointsPerUnit: p.rewardPointsPerUnit,
                        bulkPricing: p.bulkPricing,
                        freeDeliveryThreshold: freeThreshold,
                        specSubtitle:
                            p.specSubtitle.isNotEmpty ? p.specSubtitle : null,
                        showWishlistButton: true,
                        showCartActions: true,
                        onTap: () => context.push(
                          '/products/${Uri.encodeComponent(p.slug)}',
                        ),
                        onToggleWishlist: () =>
                            ProductCardCoordinator.handleWishlistToggle(
                          context: context,
                          ref: ref,
                          productId: p.id,
                          fallbackRoute:
                              '/products/${Uri.encodeComponent(p.slug)}',
                        ),
                        onAddToCart: () =>
                            ProductCardCoordinator.handleAddToCart(
                          context: context,
                          ref: ref,
                          hasMultipleVariants: p.hasMultipleVariants,
                          request: CartAddRequest(
                            productId: p.id,
                            variantId: variantId,
                            quantity: p.moq,
                            expectedUnitPrice: p.price,
                            name: p.name,
                            slug: p.slug,
                            brand: p.brand,
                            imageUrl: p.imageUrl,
                            unit: p.unit.isNotEmpty ? p.unit : 'unit',
                            price: p.price,
                            mrp: p.mrp,
                            moq: p.moq,
                            maxOrderQuantity: p.maxOrderQuantity,
                            maxStock: effectiveStock,
                            isAsap60: p.isAsap60,
                            vendorId: p.vendorId.isNotEmpty
                                ? p.vendorId
                                : 'vnd-apex-01',
                            vendorName: p.vendorName.isNotEmpty
                                ? p.vendorName
                                : 'Buildora Verified Supplier',
                          ),
                        ),
                        onIncrement: () =>
                            ProductCardCoordinator.handleStepQuantity(
                          context: context,
                          ref: ref,
                          productId: p.id,
                          variantId: variantId,
                          nextQuantity: cartQty + 1,
                        ),
                        onDecrement: () =>
                            ProductCardCoordinator.handleStepQuantity(
                          context: context,
                          ref: ref,
                          productId: p.id,
                          variantId: variantId,
                          nextQuantity: cartQty - 1,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// Sticky bottom PDP action bar integrated with live Wishlist & Cart state.
class ProductStickyBottomBar extends ConsumerWidget {
  final ProductDetailsViewState state;
  final VoidCallback onAddToCartHook;
  final VoidCallback onWishlistHook;

  const ProductStickyBottomBar({
    super.key,
    required this.state,
    required this.onAddToCartHook,
    required this.onWishlistHook,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prod = state.product;
    final status = state.availabilityStatus;
    final canOrder = status == ProductAvailabilityStatus.inStock ||
        status == ProductAvailabilityStatus.lowStock;
    final variant = state.selectedVariant;
    final variantLabel = variant?.name ?? '';

    final cartState = ref.watch(cartProvider);
    final wishlistState = ref.watch(wishlistProvider);

    final activeVariantId = variant?.id;
    final cartQty =
        prod == null ? 0 : cartState.quantityFor(prod.id, activeVariantId);
    final isCartBusy =
        prod != null && cartState.isLineBusy(prod.id, activeVariantId);
    final isWishlisted = prod != null && wishlistState.contains(prod.id);
    final isWishBusy = prod != null && wishlistState.isPending(prod.id);
    final hasWishError = prod != null && wishlistState.hasError(prod.id);
    final minQty = math.min(
      state.effectiveMinOrderQty,
      math.max(1, state.effectiveAvailableStock),
    );

    return Container(
      key: const Key('pdp_sticky_bottom_bar'),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: AppShadows.stickyBar,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (variantLabel.isNotEmpty)
                    Text(
                      variantLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  Text(
                    AppConstants.formatInr(state.effectivePrice),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                  ),
                ],
              ),
              const SizedBox(width: AppSpacing.md),
              AnimatedWishlistButton(
                key: const Key('pdp_wishlist_hook_button'),
                isWishlisted: isWishlisted,
                isLoading: isWishBusy,
                hasError: hasWishError,
                outlinedBorder: true,
                size: 44,
                onPressed: onWishlistHook,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: cartQty > 0 && prod != null
                    ? Row(
                        children: [
                          CartQuantitySelector(
                            key: const Key('pdp_quantity_selector'),
                            quantity: cartQty,
                            minQuantity: minQty,
                            maxQuantity: state.effectiveAvailableStock,
                            isLoading: isCartBusy,
                            onDecrement: () =>
                                ProductCardCoordinator.handleStepQuantity(
                              context: context,
                              ref: ref,
                              productId: prod.id,
                              variantId: activeVariantId,
                              nextQuantity: cartQty - 1,
                            ),
                            onIncrement: () =>
                                ProductCardCoordinator.handleStepQuantity(
                              context: context,
                              ref: ref,
                              productId: prod.id,
                              variantId: activeVariantId,
                              nextQuantity: cartQty + 1,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: BuildoraButton(
                              key: const Key('pdp_view_cart_button'),
                              height: 40,
                              variant: BuildoraButtonVariant.navy,
                              label: 'View Cart',
                              onPressed: () => context.push(RouteNames.cart),
                            ),
                          ),
                        ],
                      )
                    : BuildoraButton(
                        key: const Key('pdp_add_to_cart_button'),
                        variant: BuildoraButtonVariant.actionGreen,
                        leadingIcon: canOrder
                            ? Icons.shopping_cart_outlined
                            : Icons.block,
                        isLoading: isCartBusy,
                        label: canOrder
                            ? 'Add to Cart'
                            : status == ProductAvailabilityStatus.unavailable
                                ? 'Unavailable'
                                : 'Out of Stock',
                        onPressed:
                            canOrder && !isCartBusy ? onAddToCartHook : null,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _SectionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgAll,
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: AppColors.brandBlue700),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            child,
          ],
        ),
      ),
    );
  }
}
