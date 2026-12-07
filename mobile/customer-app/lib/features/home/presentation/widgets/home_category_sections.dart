import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/category_card.dart';
import '../../../../common/widgets/section_header.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/home_entities.dart';
import '../../domain/repositories/home_repository.dart';

/// Horizontally scrollable active categories strip synced from `/api/v1/taxonomy`.
class QuickCategoryStrip extends StatelessWidget {
  final HomeSectionSlice<List<HomeCategory>> slice;

  const QuickCategoryStrip({
    super.key,
    required this.slice,
  });

  @override
  Widget build(BuildContext context) {
    if (slice.isLoading && slice.data.isEmpty) {
      return SizedBox(
        height: 98,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: 5,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
          itemBuilder: (_, __) => Column(
            children: [
              ShimmerBox(width: 58, height: 58, borderRadius: AppRadius.lgAll),
              const SizedBox(height: 6),
              const ShimmerBox(width: 56, height: 10),
            ],
          ),
        ),
      );
    }

    if (slice.data.isEmpty) {
      return const SizedBox.shrink();
    }

    final totalItems = slice.data.length + 2;

    return SizedBox(
      height: 102,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: totalItems,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (ctx, idx) {
          if (idx == slice.data.length) {
            return _QuickActionShortcutTile(
              key: const Key('quick_cat_new_launches'),
              label: 'New Launches',
              icon: Icons.rocket_launch_outlined,
              bgColor: AppColors.brandBlue50,
              borderColor: AppColors.brandBlue500.withValues(alpha: 0.25),
              iconColor: AppColors.brandBlue800,
              labelColor: AppColors.brandBlue900,
              onTap: () => ctx.push(RouteNames.newLaunches),
            );
          }
          if (idx == slice.data.length + 1) {
            return _QuickActionShortcutTile(
              key: const Key('quick_cat_deals'),
              label: 'Deals',
              icon: Icons.local_offer_outlined,
              bgColor: AppColors.brandOrange50,
              borderColor: AppColors.brandOrange500.withValues(alpha: 0.35),
              iconColor: AppColors.brandOrange600,
              labelColor: AppColors.brandOrange700,
              onTap: () => ctx.push(RouteNames.deals),
            );
          }

          final category = slice.data[idx];
          return BuildoraFadeIn(
            duration: Duration(milliseconds: 180 + (idx.clamp(0, 5) * 40)),
            child: InkWell(
              key: Key('quick_cat_${category.slug}'),
              borderRadius: AppRadius.mdAll,
              onTap: () =>
                  ctx.push('/categories/${Uri.encodeComponent(category.slug)}'),
              child: SizedBox(
                width: 82,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppColors.brandBlue50,
                        borderRadius: AppRadius.lgAll,
                        border: Border.all(
                          color: AppColors.brandBlue500.withValues(alpha: 0.2),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: BuildoraNetworkImage.isValidRemoteUrl(
                              category.imageUrl)
                          ? BuildoraNetworkImage(
                              imageUrl: category.imageUrl,
                              fit: BoxFit.cover,
                              fallbackIcon: Icons.architecture_rounded,
                            )
                          : const Icon(
                              Icons.architecture_rounded,
                              color: AppColors.brandBlue800,
                              size: 26,
                            ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      category.name,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textBody,
                            fontWeight: FontWeight.w700,
                            height: 1.15,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Responsive "Explore Categories" grid (`2` columns mobile, `3–4` tablet)
/// displaying verified active categories and product counts only when non-zero.
class ExploreCategoriesSection extends StatelessWidget {
  final HomeSectionSlice<List<HomeCategory>> slice;
  final VoidCallback onRetry;

  const ExploreCategoriesSection({
    super.key,
    required this.slice,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final columns = AppDimensions.productGridCrossAxisCount(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BuildoraSectionHeader(
          title: 'Explore Categories',
          subtitle: 'Verified active material categories',
          actionLabel: 'Categories',
          onActionTap: () => context.go(RouteNames.categories),
        ),
        const SizedBox(height: AppSpacing.md),
        if (slice.isLoading && slice.data.isEmpty)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 4,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
              childAspectRatio: 0.96,
            ),
            itemBuilder: (_, __) => ShimmerBox(
              height: 140,
              borderRadius: AppRadius.lgAll,
            ),
          )
        else if (slice.errorMessage != null && slice.data.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.errorBg.withValues(alpha: 0.6),
              borderRadius: AppRadius.lgAll,
              border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.error),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    slice.errorMessage!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                TextButton(
                  onPressed: onRetry,
                  child: const Text('Retry'),
                ),
              ],
            ),
          )
        else if (slice.data.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: AppRadius.lgAll,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Text(
                  'No active categories available right now.',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => context.push(RouteNames.productListing),
                  child: const Text('Open Full Catalogue'),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: slice.data.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
              childAspectRatio: 0.95,
            ),
            itemBuilder: (ctx, idx) {
              final cat = slice.data[idx];
              return BuildoraCategoryCard(
                key: Key('explore_cat_${cat.id}'),
                name: cat.name,
                imageUrl: cat.imageUrl,
                badgeText: cat.countLabel,
                onTap: () =>
                    ctx.push('/categories/${Uri.encodeComponent(cat.slug)}'),
              );
            },
          ),
      ],
    );
  }
}

class _QuickActionShortcutTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color bgColor;
  final Color borderColor;
  final Color iconColor;
  final Color labelColor;
  final VoidCallback onTap;

  const _QuickActionShortcutTile({
    super.key,
    required this.label,
    required this.icon,
    required this.bgColor,
    required this.borderColor,
    required this.iconColor,
    required this.labelColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: AppRadius.mdAll,
      onTap: onTap,
      child: SizedBox(
        width: 82,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: AppRadius.lgAll,
                border: Border.all(color: borderColor),
              ),
              child: Icon(icon, color: iconColor, size: 26),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: labelColor,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
