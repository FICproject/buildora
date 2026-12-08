import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../constants/app_constants.dart';
import '../../core/animations/app_animations.dart';
import '../../features/cart/presentation/widgets/cart_quantity_selector.dart';
import '../../features/products/domain/entities/product_entities.dart';
import '../../features/wishlist/presentation/widgets/animated_wishlist_button.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'bulk_pricing_sheet.dart';
import 'status_badge.dart';

/// Mobile-first BUILDORA 60 product card with square 1:1 image showcase,
/// ASAP/discount badges, animated wishlist toggle, untruncated INR pricing,
/// (Incl GST), bulk slab trigger, free delivery hint, and Add-to-Cart / Options CTA.
class BuildoraProductCard extends StatefulWidget {
  final String name;
  final String? brand;
  final String? imageUrl;
  final List<String> imageUrls;
  final double sellingPrice;
  final double mrp;
  final int? discountPercent;
  final String unit;
  final int availableStock;
  final bool isAsap60;
  final bool isWishlisted;
  final bool isWishlistLoading;
  final bool hasWishlistError;
  final int cartQuantity;
  final bool isCartLoading;
  final int minOrderQuantity;
  final int? maxOrderQuantity;
  final bool hasMultipleVariants;
  final int variantCount;
  final bool showWishlistButton;
  final bool showCartActions;
  final int rewardPointsPerUnit;
  final List<BulkPricingTier> bulkPricing;
  final double? freeDeliveryThreshold;
  final String? specSubtitle;
  final bool showGstLabel;
  final bool categoryListingMode;
  final VoidCallback? onTap;
  final VoidCallback? onToggleWishlist;
  final VoidCallback? onAddToCart;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  const BuildoraProductCard({
    super.key,
    required this.name,
    required this.sellingPrice,
    required this.mrp,
    required this.unit,
    this.discountPercent,
    this.brand,
    this.imageUrl,
    this.imageUrls = const [],
    this.availableStock = 10,
    this.isAsap60 = true,
    this.isWishlisted = false,
    this.isWishlistLoading = false,
    this.hasWishlistError = false,
    this.cartQuantity = 0,
    this.isCartLoading = false,
    this.minOrderQuantity = 1,
    this.maxOrderQuantity,
    this.hasMultipleVariants = false,
    this.variantCount = 0,
    this.showWishlistButton = true,
    this.showCartActions = true,
    this.rewardPointsPerUnit = 0,
    this.bulkPricing = const [],
    this.freeDeliveryThreshold,
    this.specSubtitle,
    this.showGstLabel = true,
    this.categoryListingMode = false,
    this.onTap,
    this.onToggleWishlist,
    this.onAddToCart,
    this.onIncrement,
    this.onDecrement,
  });

  /// Consistent grid/carousel card extent for a 1:1 product image + compact body.
  static double preferredGridExtent({
    required double cardWidth,
    double textScale = 1.0,
  }) {
    final scale = textScale.clamp(1.0, 1.3);
    final imageSide = math.max(96.0, cardWidth - 16.0);
    return imageSide + (216.0 * scale);
  }

  /// Compact category-listing grid extent with larger prominent image area and zero filler gaps.
  static double preferredCategoryGridExtent({
    required double cardWidth,
    double textScale = 1.0,
  }) {
    final scale = textScale.clamp(1.0, 1.3);
    final innerWidth = math.max(112.0, cardWidth - 14.0);
    final imageHeight = (innerWidth * 1.10).clamp(124.0, 195.0);
    return imageHeight + (154.0 * scale);
  }

  @override
  State<BuildoraProductCard> createState() => _BuildoraProductCardState();
}

class _BuildoraProductCardState extends State<BuildoraProductCard> {
  PageController? _imagePageController;
  int _activeImageIdx = 0;

  List<String> get _effectiveImages {
    final cleaned = widget.imageUrls
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (cleaned.isNotEmpty) return cleaned;
    final single = (widget.imageUrl ?? '').trim();
    return single.isNotEmpty ? <String>[single] : const <String>[];
  }

  int get _discountPercent {
    if (widget.mrp <= widget.sellingPrice || widget.mrp <= 0) return 0;
    if (widget.discountPercent != null && widget.discountPercent! > 0) {
      return widget.discountPercent!;
    }
    return (((widget.mrp - widget.sellingPrice) / widget.mrp) * 100).round();
  }

  @override
  void initState() {
    super.initState();
    if (_effectiveImages.length > 1) {
      _imagePageController = PageController();
    }
  }

  @override
  void didUpdateWidget(covariant BuildoraProductCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final multi = _effectiveImages.length > 1;
    if (multi && _imagePageController == null) {
      _imagePageController = PageController();
      _activeImageIdx = 0;
    } else if (!multi && _imagePageController != null) {
      _imagePageController?.dispose();
      _imagePageController = null;
      _activeImageIdx = 0;
    }
  }

  @override
  void dispose() {
    _imagePageController?.dispose();
    super.dispose();
  }

  Widget _buildSingleImage(String url) {
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.contain,
      placeholder: (_, __) => const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      errorWidget: (_, __, ___) => const Icon(
        Icons.inventory_2_outlined,
        color: AppColors.textMuted,
        size: 36,
      ),
    );
  }

  double _resolveImageHeight(
    BoxConstraints constraints,
    double textScale,
  ) {
    final hasSpeedOrBrand = widget.isAsap60 ||
        (widget.brand != null && widget.brand!.trim().isNotEmpty);

    if (widget.categoryListingMode) {
      final ideal = (constraints.maxWidth * 1.10).clamp(124.0, 195.0);
      if (!constraints.hasBoundedHeight) return ideal;
      final estimatedMinContent =
          (116.0 + (hasSpeedOrBrand ? 22.0 : 0.0)) * textScale;
      final maxAllowed = math.max(
        104.0,
        constraints.maxHeight - estimatedMinContent,
      );
      return math.min(ideal, maxAllowed);
    }

    final idealSquare = math.max(92.0, constraints.maxWidth - 16.0);
    if (!constraints.hasBoundedHeight) return idealSquare;

    // Reserve minimal height needed for metadata, price, and CTA so tight test bounds never overflow
    final hasBulk = widget.bulkPricing.isNotEmpty;
    final hasFreeDel =
        widget.freeDeliveryThreshold != null && widget.freeDeliveryThreshold! > 0;
    final estimatedMinContent = 138.0 +
        (hasSpeedOrBrand ? 22.0 : 0.0) +
        (hasBulk ? 20.0 : 0.0) +
        (hasFreeDel ? 16.0 : 0.0);
    final maxAllowedImage = math.max(
      84.0,
      constraints.maxHeight - 16.0 - estimatedMinContent,
    );
    return math.min(idealSquare, maxAllowedImage);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35);
    final outOfStock = widget.availableStock <= 0;
    final images = _effectiveImages;
    final discount = _discountPercent;
    final hasBrand = widget.brand != null && widget.brand!.trim().isNotEmpty;
    final cleanSpec = (widget.specSubtitle ?? '').trim();
    final showSpec = cleanSpec.isNotEmpty &&
        cleanSpec.toLowerCase() != widget.unit.trim().toLowerCase();
    final isCategoryCompact = widget.categoryListingMode;
    final ctaHeight = isCategoryCompact ? 34.0 : 36.0;

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card,
        ),
        padding: EdgeInsets.all(isCategoryCompact ? 7 : AppSpacing.sm),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final imageHeight = _resolveImageHeight(constraints, textScale);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Prominent Product Image Stage + Top Badges
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: AppRadius.mdAll,
                      child: Container(
                        key: isCategoryCompact
                            ? Key('cat_card_image_stage_${widget.name}')
                            : null,
                        height: imageHeight,
                        width: double.infinity,
                        color: isCategoryCompact
                            ? const Color(0xFFF6F8FB)
                            : AppColors.surfaceSubtle,
                        padding: EdgeInsets.all(isCategoryCompact ? 4 : 6),
                        child: images.isEmpty
                            ? const Icon(
                                Icons.inventory_2_outlined,
                                color: AppColors.textMuted,
                                size: 36,
                              )
                            : images.length == 1
                                ? _buildSingleImage(images.first)
                                : PageView.builder(
                                    key: Key('card_image_pager_${widget.name}'),
                                    controller: _imagePageController,
                                    itemCount: images.length,
                                    onPageChanged: (i) =>
                                        setState(() => _activeImageIdx = i),
                                    itemBuilder: (_, idx) =>
                                        _buildSingleImage(images[idx]),
                                  ),
                      ),
                    ),
                    if (images.length > 1)
                      Positioned(
                        bottom: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.48),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children:
                                List.generate(images.length.clamp(0, 5), (i) {
                              final active = i == _activeImageIdx;
                              return Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 1.5),
                                width: active ? 8 : 4,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: active
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    if (discount > 0)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: StatusBadge(
                          label: '$discount% OFF',
                          tone: StatusBadgeTone.orange,
                        ),
                      ),
                    if (widget.showWishlistButton)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: AnimatedWishlistButton(
                          isWishlisted: widget.isWishlisted,
                          isLoading: widget.isWishlistLoading,
                          hasError: widget.hasWishlistError,
                          size: isCategoryCompact ? 28 : 30,
                          onPressed: widget.onToggleWishlist,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),

                // 2. Compact 60-Min Speed Pill & Brand
                if (widget.isAsap60 || hasBrand) ...[
                  Row(
                    children: [
                      if (widget.isAsap60)
                        Container(
                          key: isCategoryCompact
                              ? Key('cat_card_asap_badge_${widget.name}')
                              : null,
                          padding: isCategoryCompact
                              ? const EdgeInsets.symmetric(
                                  horizontal: 4.5,
                                  vertical: 1.5,
                                )
                              : const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2.5,
                                ),
                          decoration: BoxDecoration(
                            color: AppColors.infoBg,
                            borderRadius: BorderRadius.circular(
                              isCategoryCompact ? AppRadius.pill : AppRadius.sm,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.bolt_rounded,
                                size: isCategoryCompact ? 9.5 : 11,
                                color: AppColors.brandBlue700,
                              ),
                              SizedBox(width: isCategoryCompact ? 1.5 : 2),
                              Text(
                                '60 MIN',
                                style: TextStyle(
                                  color: AppColors.brandBlue700,
                                  fontSize: isCategoryCompact ? 8.5 : 10,
                                  fontWeight: FontWeight.w800,
                                  height: 1.1,
                                  letterSpacing: isCategoryCompact ? 0 : 0.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (widget.isAsap60 && hasBrand)
                        SizedBox(width: isCategoryCompact ? 5 : 6),
                      if (hasBrand)
                        Expanded(
                          child: Text(
                            widget.brand!.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  fontSize: isCategoryCompact ? 11 : null,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: isCategoryCompact ? 3 : 4),
                ],

                // 3. Product Name (& optional Unit/Spec subtitle on non-category surfaces)
                Text(
                  widget.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: isCategoryCompact ? 12.5 : 13,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                ),
                if (!isCategoryCompact) ...[
                  const SizedBox(height: 2),
                  Text(
                    [
                      'Per ${widget.unit}',
                      if (widget.rewardPointsPerUnit > 0)
                        '+${widget.rewardPointsPerUnit} pts',
                      if (showSpec) cleanSpec,
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                  ),
                ],
                SizedBox(height: isCategoryCompact ? 4 : 6),

                // 4. Untruncated INR Selling Price & Original MRP
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 5,
                  runSpacing: 1,
                  children: [
                    Text(
                      AppConstants.formatInr(widget.sellingPrice),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: isCategoryCompact ? 15 : 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                    ),
                    if (widget.mrp > widget.sellingPrice)
                      Text(
                        AppConstants.formatInr(widget.mrp),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: isCategoryCompact ? 11 : 11.5,
                              decoration: TextDecoration.lineThrough,
                              color: AppColors.textMuted,
                            ),
                      ),
                    if (widget.showGstLabel && !isCategoryCompact)
                      const Text(
                        '(Incl GST)',
                        style: TextStyle(
                          fontSize: 9.5,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
                if (!isCategoryCompact && widget.bulkPricing.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  BulkPriceTriggerChip(
                    productName: widget.name,
                    basePrice: widget.sellingPrice,
                    unit: widget.unit,
                    tiers: widget.bulkPricing,
                    compact: true,
                  ),
                ],
                if (!isCategoryCompact &&
                    widget.freeDeliveryThreshold != null &&
                    widget.freeDeliveryThreshold! > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Free Delivery on ${AppConstants.formatInr(widget.freeDeliveryThreshold!)}+',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: AppColors.actionGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],

                if (constraints.hasBoundedHeight) const Spacer(),
                const SizedBox(height: 6),

                // 5. Stock Availability / Add-to-Cart CTA
                if (outOfStock)
                  Container(
                    height: ctaHeight,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: AppRadius.smAll,
                    ),
                    child: Text(
                      'Out of Stock',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  )
                else if (!widget.showCartActions)
                  Container(
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.successBg,
                      borderRadius: AppRadius.smAll,
                    ),
                    child: Text(
                      'In Stock',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  )
                else if (widget.hasMultipleVariants)
                  SizedBox(
                    width: double.infinity,
                    height: ctaHeight,
                    child: OutlinedButton(
                      onPressed: widget.isCartLoading ? null : widget.onAddToCart,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                            color: AppColors.actionGreen, width: 1.3),
                        foregroundColor: AppColors.actionGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size(0, ctaHeight),
                        shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.smAll),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              widget.variantCount > 1
                                  ? '${widget.variantCount} Options'
                                  : 'SELECT OPTION',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (widget.cartQuantity > 0) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: AppColors.actionGreen,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${widget.cartQuantity}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                else
                  AnimatedSwitcher(
                    duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
                    child: widget.cartQuantity > 0
                        ? SizedBox(
                            key: const ValueKey<String>('stepper'),
                            width: double.infinity,
                            child: CartQuantitySelector(
                              quantity: widget.cartQuantity,
                              minQuantity: math.min(
                                widget.minOrderQuantity,
                                widget.maxOrderQuantity != null &&
                                        widget.maxOrderQuantity! > 0
                                    ? math.min(widget.availableStock,
                                        widget.maxOrderQuantity!)
                                    : widget.availableStock,
                              ),
                              maxQuantity: widget.maxOrderQuantity != null &&
                                      widget.maxOrderQuantity! > 0
                                  ? math.min(widget.availableStock,
                                      widget.maxOrderQuantity!)
                                  : widget.availableStock,
                              isLoading: widget.isCartLoading,
                              compact: true,
                              onDecrement: widget.onDecrement,
                              onIncrement: widget.onIncrement,
                            ),
                          )
                        : SizedBox(
                            key: const ValueKey<String>('add_btn'),
                            width: double.infinity,
                            height: ctaHeight,
                            child: OutlinedButton(
                              onPressed: widget.isCartLoading
                                  ? null
                                  : widget.onAddToCart,
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                  color: AppColors.actionGreen,
                                  width: 1.3,
                                ),
                                foregroundColor: AppColors.actionGreen,
                                padding: EdgeInsets.zero,
                                minimumSize: Size(0, ctaHeight),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.smAll,
                                ),
                              ),
                              child: widget.isCartLoading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          AppColors.actionGreen,
                                        ),
                                      ),
                                    )
                                  : const Text(
                                      'ADD TO CART',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                          ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
