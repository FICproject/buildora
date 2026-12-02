import 'package:flutter/material.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/category_entities.dart';

/// Vertical Main Category navigation rail for standard mobile and tablet split layout.
class MainCategoryRail extends StatelessWidget {
  final List<MainCategoryNode> categories;
  final String? selectedId;
  final ValueChanged<MainCategoryNode> onSelect;
  final double width;

  const MainCategoryRail({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.onSelect,
    this.width = 96,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: AppColors.surfaceSubtle,
        border: Border(
          right: BorderSide(color: AppColors.border),
        ),
      ),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final main = categories[index];
          final isSelected = main.id == selectedId;
          return Material(
            color: isSelected ? AppColors.surfaceWhite : Colors.transparent,
            child: InkWell(
              key: Key('main_cat_rail_${main.slug}'),
              onTap: () => onSelect(main),
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : BuildoraMotion.fast,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: isSelected
                          ? AppColors.brandOrange600
                          : Colors.transparent,
                      width: 3.5,
                    ),
                    bottom: const BorderSide(
                      color: AppColors.border,
                      width: 0.75,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.brandOrange50
                            : AppColors.brandBlue50,
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(
                          color: isSelected
                              ? AppColors.brandOrange500
                              : AppColors.border,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child:
                          BuildoraNetworkImage.isValidRemoteUrl(main.imageUrl)
                              ? BuildoraNetworkImage(
                                  imageUrl: main.imageUrl,
                                  fit: BoxFit.cover,
                                  fallbackIcon: Icons.apartment_rounded,
                                )
                              : Icon(
                                  Icons.apartment_rounded,
                                  size: 22,
                                  color: isSelected
                                      ? AppColors.brandOrange600
                                      : AppColors.brandBlue700,
                                ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      main.name,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: isSelected
                                ? AppColors.brandBlue900
                                : AppColors.textSecondary,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w600,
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

/// Compact horizontal selector bar for very narrow viewports (< 360px width).
class MainCategoryChipStrip extends StatelessWidget {
  final List<MainCategoryNode> categories;
  final String? selectedId;
  final ValueChanged<MainCategoryNode> onSelect;

  const MainCategoryChipStrip({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final main = categories[index];
          final isSelected = main.id == selectedId;
          return ChoiceChip(
            key: Key('main_cat_chip_${main.slug}'),
            label: Text(main.name),
            selected: isSelected,
            showCheckmark: false,
            onSelected: (_) => onSelect(main),
            selectedColor: AppColors.brandBlue800,
            backgroundColor: AppColors.surfaceSubtle,
            side: BorderSide(
              color: isSelected ? AppColors.brandBlue800 : AppColors.border,
            ),
            labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: isSelected ? Colors.white : AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
          );
        },
      ),
    );
  }
}

/// Clean mobile-first card representing an active Child Category.
class ChildCategoryGridCard extends StatelessWidget {
  final ChildCategoryNode category;
  final VoidCallback onTap;
  final int animationIndex;

  const ChildCategoryGridCard({
    super.key,
    required this.category,
    required this.onTap,
    this.animationIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    final typeCount = category.productTypes.length;
    return BuildoraFadeIn(
      duration: Duration(
        milliseconds: 170 + (animationIndex.clamp(0, 6) * 30),
      ),
      child: Material(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        child: InkWell(
          key: Key('child_cat_card_${category.slug}'),
          onTap: onTap,
          borderRadius: AppRadius.lgAll,
          child: Ink(
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadius.lgAll,
              border: Border.all(color: AppColors.border),
              boxShadow: AppShadows.card,
            ),
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.brandBlue50,
                      borderRadius: AppRadius.mdAll,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: BuildoraNetworkImage.isValidRemoteUrl(
                      category.imageUrl,
                    )
                        ? BuildoraNetworkImage(
                            imageUrl: category.imageUrl,
                            fit: BoxFit.cover,
                            fallbackIcon: Icons.category_outlined,
                          )
                        : const Icon(
                            Icons.category_outlined,
                            color: AppColors.brandBlue700,
                            size: 28,
                          ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  category.name,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                ),
                if (category.hasProducts || typeCount > 0) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 4,
                    runSpacing: 2,
                    children: [
                      if (category.hasProducts)
                        Text(
                          '${category.productCount} ${category.productCount == 1 ? 'item' : 'items'}',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: AppColors.brandOrange600,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      if (category.hasProducts && typeCount > 0)
                        Text(
                          '•',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: AppColors.textMuted,
                                  ),
                        ),
                      if (typeCount > 0)
                        Text(
                          '$typeCount ${typeCount == 1 ? 'type' : 'types'}',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive chips/cards for nested 4th-tier Product Types under a Child Category.
class ProductTypeChipGrid extends StatelessWidget {
  final List<ProductTypeNode> productTypes;
  final ValueChanged<ProductTypeNode> onSelect;

  const ProductTypeChipGrid({
    super.key,
    required this.productTypes,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: productTypes.map((pt) {
        return InkWell(
          key: Key('product_type_${pt.slug}'),
          onTap: () => onSelect(pt),
          borderRadius: AppRadius.mdAll,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: AppColors.border),
              boxShadow: AppShadows.card,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.layers_outlined,
                  size: 16,
                  color: AppColors.brandBlue700,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    pt.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                if (pt.hasProducts) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandOrange50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${pt.productCount}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.brandOrange600,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Lightweight search results across Main Categories, Child Categories, and Product Types.
class CategorySearchResultsView extends StatelessWidget {
  final String query;
  final List<CategorySearchHit> hits;
  final ValueChanged<CategorySearchHit> onSelectHit;
  final VoidCallback onClear;

  const CategorySearchResultsView({
    super.key,
    required this.query,
    required this.hits,
    required this.onSelectHit,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    if (hits.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BuildoraEmptyState(
                icon: Icons.search_off_rounded,
                title: 'No matching categories',
                subtitle:
                    'No active categories or product types matched "$query".',
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: 180,
                child: BuildoraOutlinedButton(
                  label: 'Clear Search',
                  onPressed: onClear,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: hits.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final hit = hits[index];
        final levelLabel = switch (hit.level) {
          CategoryHierarchyLevel.main => 'Main Category',
          CategoryHierarchyLevel.child => 'Category',
          CategoryHierarchyLevel.productType => 'Product Type',
        };
        final badgeBg = switch (hit.level) {
          CategoryHierarchyLevel.main => AppColors.brandBlue50,
          CategoryHierarchyLevel.child => AppColors.surfaceSubtle,
          CategoryHierarchyLevel.productType => AppColors.brandOrange50,
        };
        final badgeFg = switch (hit.level) {
          CategoryHierarchyLevel.main => AppColors.brandBlue800,
          CategoryHierarchyLevel.child => AppColors.textSecondary,
          CategoryHierarchyLevel.productType => AppColors.brandOrange600,
        };

        return Material(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.lgAll,
          child: InkWell(
            key: Key('cat_search_hit_${hit.level.name}_${hit.slug}'),
            onTap: () => onSelectHit(hit),
            borderRadius: AppRadius.lgAll,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: AppRadius.lgAll,
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.brandBlue50,
                      borderRadius: AppRadius.mdAll,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: BuildoraNetworkImage.isValidRemoteUrl(hit.imageUrl)
                        ? BuildoraNetworkImage(
                            imageUrl: hit.imageUrl,
                            fit: BoxFit.cover,
                            fallbackIcon: Icons.category_outlined,
                          )
                        : const Icon(
                            Icons.category_outlined,
                            color: AppColors.brandBlue700,
                            size: 22,
                          ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                hit.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                levelLabel,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: badgeFg,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                hit.breadcrumbText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                              ),
                            ),
                            if (hit.productCount > 0)
                              Text(
                                '${hit.productCount} ${hit.productCount == 1 ? 'item' : 'items'}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: AppColors.brandOrange600,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Loading skeleton matching BUILDORA's category rail & grid layout.
class CategoriesShimmerSkeleton extends StatelessWidget {
  const CategoriesShimmerSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 360;
        if (isCompact) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: 4,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (_, __) =>
                        const ShimmerBox(width: 90, height: 38),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: AppSpacing.sm,
                      crossAxisSpacing: AppSpacing.sm,
                      childAspectRatio: 0.9,
                    ),
                    itemCount: 6,
                    itemBuilder: (_, __) => const ShimmerBox(height: 120),
                  ),
                ),
              ],
            ),
          );
        }

        return Row(
          children: [
            Container(
              width: 92,
              padding: const EdgeInsets.all(AppSpacing.sm),
              color: AppColors.surfaceSubtle,
              child: ListView.separated(
                itemCount: 5,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (_, __) => const Column(
                  children: [
                    ShimmerBox(width: 44, height: 44),
                    SizedBox(height: 6),
                    ShimmerBox(width: 64, height: 10),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ShimmerBox(height: 62),
                    const SizedBox(height: AppSpacing.md),
                    Expanded(
                      child: GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: AppSpacing.sm,
                          crossAxisSpacing: AppSpacing.sm,
                          childAspectRatio: 0.92,
                        ),
                        itemCount: 6,
                        itemBuilder: (_, __) => const ShimmerBox(height: 120),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
