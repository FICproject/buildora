import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Shimmer placeholder block respecting reduced-motion accessibility settings.
class ShimmerBox extends StatelessWidget {
  final double? width;
  final double height;
  final BorderRadius? borderRadius;

  const ShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: borderRadius ?? AppRadius.mdAll,
      ),
    );

    if (MediaQuery.disableAnimationsOf(context)) {
      return box;
    }

    return Shimmer.fromColors(
      baseColor: AppColors.surfaceSubtle,
      highlightColor: Colors.white,
      child: box,
    );
  }
}

/// Product card skeleton placeholder for grids and carousels.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: ShimmerBox(height: double.infinity),
          ),
          SizedBox(height: AppSpacing.sm),
          ShimmerBox(width: 72, height: 10),
          SizedBox(height: AppSpacing.xs),
          ShimmerBox(height: 14),
          SizedBox(height: AppSpacing.xs),
          ShimmerBox(width: 90, height: 12),
          SizedBox(height: AppSpacing.sm),
          ShimmerBox(height: 32),
        ],
      ),
    );
  }
}
