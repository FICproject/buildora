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
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Bounded cards (GridView / carousel with fixed extent) stretch the
          // image skeleton vertically; unbounded sliver footers must size cleanly.
          final hasBoundedHeight = constraints.hasBoundedHeight;
          return Column(
            mainAxisSize: hasBoundedHeight ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasBoundedHeight)
                const Expanded(
                  flex: 5,
                  child: ShimmerBox(height: double.infinity),
                )
              else
                const ShimmerBox(height: 120),
              const SizedBox(height: AppSpacing.sm),
              const ShimmerBox(width: 72, height: 10),
              const SizedBox(height: AppSpacing.xs),
              const ShimmerBox(height: 14),
              const SizedBox(height: AppSpacing.xs),
              const ShimmerBox(width: 90, height: 12),
              const SizedBox(height: AppSpacing.sm),
              const ShimmerBox(height: 32),
            ],
          );
        },
      ),
    );
  }
}
