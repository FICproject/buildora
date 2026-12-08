import 'package:flutter/material.dart';
import '../../constants/app_constants.dart';
import '../../features/products/domain/entities/product_entities.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Compact clickable bulk slab trigger displayed on PDP & Cards,
/// opening [BuildoraBulkPricingSheet]. Mirrors Customer Web `BulkPriceTrigger.tsx`.
class BulkPriceTriggerChip extends StatelessWidget {
  final String productName;
  final double basePrice;
  final String unit;
  final List<BulkPricingTier> tiers;
  final bool compact;

  const BulkPriceTriggerChip({
    super.key,
    required this.productName,
    required this.basePrice,
    required this.unit,
    required this.tiers,
    this.compact = false,
  });

  double get _lowestUnitPrice {
    var best = tiers.first.unitPrice;
    for (final t in tiers) {
      if (t.unitPrice > 0 && (best <= 0 || t.unitPrice < best)) {
        best = t.unitPrice;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    if (tiers.isEmpty) return const SizedBox.shrink();
    return InkWell(
      key: const Key('bulk_price_trigger_chip'),
      onTap: () => BuildoraBulkPricingSheet.show(
        context,
        productName: productName,
        basePrice: basePrice,
        unit: unit,
        tiers: tiers,
      ),
      borderRadius: AppRadius.mdAll,
      child: Container(
        padding: compact
            ? const EdgeInsets.symmetric(vertical: 1)
            : const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: compact
            ? null
            : BoxDecoration(
                color: AppColors.brandBlue50,
                borderRadius: AppRadius.mdAll,
                border: Border.all(
                  color: AppColors.brandBlue700.withValues(alpha: 0.28),
                ),
              ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                'Bulk price ${AppConstants.formatInr(_lowestUnitPrice)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 11 : 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandBlue700,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              size: compact ? 14 : 16,
              color: AppColors.brandBlue700,
            ),
          ],
        ),
      ),
    );
  }
}

/// Mobile modal equivalent of Customer Website `BulkPricingModal.tsx`,
/// showing sorted quantity slabs, per-unit prices, discount % badges,
/// best-value tier highlight, and automatic cart/checkout application note.
class BuildoraBulkPricingSheet extends StatelessWidget {
  final String productName;
  final double basePrice;
  final String unit;
  final List<BulkPricingTier> tiers;

  const BuildoraBulkPricingSheet({
    super.key,
    required this.productName,
    required this.basePrice,
    required this.unit,
    required this.tiers,
  });

  static Future<void> show(
    BuildContext context, {
    required String productName,
    required double basePrice,
    required String unit,
    required List<BulkPricingTier> tiers,
  }) {
    final sorted = List<BulkPricingTier>.from(tiers)
      ..sort((a, b) => a.minQuantity.compareTo(b.minQuantity));
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) => BuildoraBulkPricingSheet(
        productName: productName,
        basePrice: basePrice,
        unit: unit,
        tiers: sorted,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sorted = List<BulkPricingTier>.from(tiers)
      ..sort((a, b) => a.minQuantity.compareTo(b.minQuantity));
    final maxMinQty = sorted.isEmpty
        ? 0
        : sorted.map((t) => t.minQuantity).reduce((a, b) => a > b ? a : b);
    final unitLabel = unit.trim().isEmpty ? 'unit' : unit.trim();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Column(
          key: const Key('bulk_pricing_sheet_root'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header aligned with Customer Website `BulkPricingModal.tsx`
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.brandBlue800, Color(0xFF2563EB)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bulk Prices',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (productName.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            productName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFDBEAFE),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('bulk_pricing_close_btn'),
                    tooltip: 'Close bulk prices',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),

            // Body — matches Customer Web BulkPricingModal.tsx
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < sorted.length; i++) ...[
                      Builder(
                        builder: (_) {
                          final t = sorted[i];
                          final isBestTier =
                              t.minQuantity == maxMinQty && maxMinQty > 0;
                          return Container(
                            margin: EdgeInsets.only(
                              bottom: i == sorted.length - 1 ? 0 : AppSpacing.sm,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm + 4,
                            ),
                            decoration: BoxDecoration(
                              color: isBestTier
                                  ? const Color(0xFFE0F2FE)
                                  : AppColors.surfaceWhite,
                              borderRadius: AppRadius.mdAll,
                              border: Border.all(
                                color: isBestTier
                                    ? const Color(0xFF7DD3FC)
                                    : AppColors.border,
                                width: isBestTier ? 1.4 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        'Buy ${t.minQuantity}+ at',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      if (t.discountPercentage > 0)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isBestTier
                                                ? Colors.white
                                                    .withValues(alpha: 0.75)
                                                : AppColors.successBg,
                                            borderRadius: AppRadius.smAll,
                                          ),
                                          child: Text(
                                            '${t.discountPercentage.round()}% OFF',
                                            style: TextStyle(
                                              color: isBestTier
                                                  ? const Color(0xFF0369A1)
                                                  : AppColors.actionGreen,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  '${AppConstants.formatInr(t.unitPrice)}/$unitLabel',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: isBestTier
                                        ? const Color(0xFF075985)
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Tiered volume discounts apply automatically to your order as item quantities increase in the cart.',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
