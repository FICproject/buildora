import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/section_header.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/home_entities.dart';
import '../../domain/repositories/home_repository.dart';
import 'home_product_section.dart';

/// New Launches promotional collections strip backed by `/api/v1/new-launches`.
class NewLaunchesSection extends StatelessWidget {
  final HomeSectionSlice<List<HomeNewLaunchCollection>> slice;
  final int selectedIndex;
  final ValueChanged<int> onSelectCollection;
  final VoidCallback onRetry;
  final ValueChanged<HomeProduct> onProductTap;
  final ValueChanged<HomeProduct>? onWishlistTap;
  final ValueChanged<HomeProduct>? onAddToCartTap;

  const NewLaunchesSection({
    super.key,
    required this.slice,
    required this.selectedIndex,
    required this.onSelectCollection,
    required this.onRetry,
    required this.onProductTap,
    this.onWishlistTap,
    this.onAddToCartTap,
  });

  @override
  Widget build(BuildContext context) {
    if (!slice.isLoading && slice.errorMessage == null && slice.data.isEmpty) {
      return const SizedBox.shrink();
    }

    final collections = slice.data;
    final activeCollection = collections.isNotEmpty
        ? collections[selectedIndex.clamp(0, collections.length - 1)]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BuildoraSectionHeader(
          title: 'New Launches',
          subtitle: 'Curated promotional collections & latest SKUs',
          actionLabel: 'View All',
          onActionTap: () => context.push(RouteNames.newLaunches),
        ),
        const SizedBox(height: AppSpacing.md),
        if (slice.isLoading && collections.isEmpty)
          ShimmerBox(height: 92, borderRadius: AppRadius.lgAll)
        else if (slice.errorMessage != null && collections.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadius.lgAll,
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome_outlined,
                    color: AppColors.brandBlue700),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    slice.errorMessage!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                TextButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          )
        else ...[
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: collections.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (ctx, idx) {
                final col = collections[idx];
                final isSelected = idx == selectedIndex;
                return InkWell(
                  key: Key('new_launch_col_${col.slug}'),
                  borderRadius: AppRadius.lgAll,
                  onTap: () => onSelectCollection(idx),
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : BuildoraMotion.fast,
                    width: 210,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.brandBlue900
                          : AppColors.surfaceWhite,
                      borderRadius: AppRadius.lgAll,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.brandBlue900
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.14)
                                : AppColors.brandOrange50,
                            borderRadius: AppRadius.mdAll,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: BuildoraNetworkImage.isValidRemoteUrl(
                                  col.imageUrl)
                              ? BuildoraNetworkImage(
                                  imageUrl: col.imageUrl,
                                  fit: BoxFit.cover,
                                  fallbackIcon: Icons.new_releases_outlined,
                                )
                              : Icon(
                                  Icons.new_releases_outlined,
                                  color: isSelected
                                      ? AppColors.brandOrange100
                                      : AppColors.brandOrange600,
                                ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                col.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                              ),
                              if (col.productCount > 0) ...[
                                const SizedBox(height: 3),
                                Text(
                                  '${col.productCount} items',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? AppColors.brandOrange100
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (activeCollection != null &&
              activeCollection.products.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            ProductHorizontalList(
              products: activeCollection.products,
              onProductTap: onProductTap,
              onWishlistTap: onWishlistTap,
              onAddToCartTap: onAddToCartTap,
            ),
          ],
        ],
      ],
    );
  }
}

/// Active coupons & promotional offers backed cleanly by `/api/v1/deals`.
class PromotionalOffersSection extends StatelessWidget {
  final HomeSectionSlice<List<HomeDealOffer>> offersSlice;

  const PromotionalOffersSection({
    super.key,
    required this.offersSlice,
  });

  @override
  Widget build(BuildContext context) {
    if (offersSlice.isLoading && offersSlice.data.isEmpty) {
      return ShimmerBox(height: 82, borderRadius: AppRadius.lgAll);
    }
    if (offersSlice.data.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BuildoraSectionHeader(
          title: 'Promotional Offers',
          subtitle: 'Active codes & contractor offers',
          actionLabel: 'All Deals',
          onActionTap: () => context.push(RouteNames.deals),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: offersSlice.data.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (ctx, idx) {
              final offer = offersSlice.data[idx];
              return InkWell(
                onTap: () => ctx.push(RouteNames.deals),
                borderRadius: AppRadius.lgAll,
                child: Container(
                  width: 248,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.brandOrange50, Colors.white],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: AppRadius.lgAll,
                    border: Border.all(
                      color: AppColors.brandOrange500.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brandOrange500,
                          borderRadius: AppRadius.mdAll,
                        ),
                        child: Text(
                          offer.code,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              offer.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            if (offer.description.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                offer.description,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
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
