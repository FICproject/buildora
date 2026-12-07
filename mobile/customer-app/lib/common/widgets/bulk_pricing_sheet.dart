import 'package:flutter/material.dart';
import '../../constants/app_constants.dart';
import '../../features/products/domain/entities/product_entities.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'app_feedback.dart';

/// Compact clickable bulk slab trigger displayed on Product Cards and PDP,
/// opening [BuildoraBulkPricingSheet]. Mirrors `BulkPriceTrigger` on Customer Web.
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
      if (t.unitPrice > 0 && t.unitPrice < best) {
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
      borderRadius: AppRadius.smAll,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 1 : 3),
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

/// Modal bottom sheet showing sorted bulk volume slabs matching Customer Website `BulkPricingModal.tsx`.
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
    return BuildoraFeedback.showBottomSheet<void>(
      context: context,
      title: 'Bulk Slab Pricing',
      child: BuildoraBulkPricingSheet(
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
    final unitLabel = unit.trim().isEmpty ? 'unit' : unit.trim();

    return Column(
      key: const Key('bulk_pricing_sheet_root'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          productName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Standard Single Unit Rate',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Text(
                '${AppConstants.formatInr(basePrice)} / $unitLabel',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (var i = 0; i < sorted.length; i++) ...[
          Builder(
            builder: (_) {
              final t = sorted[i];
              final isBestTier = i == sorted.length - 1;
              return Container(
                margin: EdgeInsets.only(
                  bottom: i == sorted.length - 1 ? 0 : AppSpacing.xs,
                ),
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: isBestTier
                      ? AppColors.brandBlue50
                      : AppColors.surfaceWhite,
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(
                    color: isBestTier
                        ? AppColors.brandBlue600
                        : AppColors.border,
                    width: isBestTier ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'Buy ${t.minQuantity}+ $unitLabel',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              if (isBestTier) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.brandBlue800,
                                    borderRadius: AppRadius.smAll,
                                  ),
                                  child: const Text(
                                    'BEST VALUE',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (t.discountPercentage > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Save ${t.discountPercentage.round()}% vs standard rate',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.actionGreen,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Text(
                      AppConstants.formatInr(t.unitPrice),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: isBestTier
                            ? AppColors.brandBlue900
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
        Text(
          'Bulk tier discount applies automatically in cart & checkout once quantity meets the minimum slab.',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
      ],
    );
  }
}
