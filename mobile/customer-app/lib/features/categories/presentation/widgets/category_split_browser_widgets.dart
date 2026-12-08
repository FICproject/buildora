import 'package:flutter/material.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../../filters/presentation/widgets/active_filter_chips_bar.dart';
import '../../domain/entities/category_entities.dart';

/// Vertical accordion navigation rail on the left side of the split-pane
/// category browser. Displays all active Main Categories while keeping only
/// the active Main Category expanded with its "All" + Child Category tiles.
class CategorySplitLeftNavRail extends StatelessWidget {
  final List<MainCategoryNode> mainCategories;
  final String selectedMainSlug;
  final String? selectedChildSlug;
  final double width;
  final ValueChanged<MainCategoryNode> onSelectMain;
  final ValueChanged<ChildCategoryNode> onSelectChild;
  final ScrollController? controller;

  const CategorySplitLeftNavRail({
    super.key,
    required this.mainCategories,
    required this.selectedMainSlug,
    required this.selectedChildSlug,
    required this.width,
    required this.onSelectMain,
    required this.onSelectChild,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final normalizedSelectedMain = selectedMainSlug.trim().toLowerCase();
    final normalizedSelectedChild = selectedChildSlug?.trim().toLowerCase();

    return Container(
      key: const Key('category_split_left_rail'),
      width: width,
      decoration: const BoxDecoration(
        color: AppColors.surfaceWhite,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: ListView.builder(
        controller: controller,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        itemCount: mainCategories.length,
        itemBuilder: (context, index) {
          final main = mainCategories[index];
          final isMainExpanded =
              main.slug.trim().toLowerCase() == normalizedSelectedMain;
          final isAllSelected =
              isMainExpanded && (normalizedSelectedChild == null || normalizedSelectedChild.isEmpty);

          return Column(
            key: Key('split_main_group_${main.slug}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MainCategoryRailTile(
                key: Key('split_main_cat_${main.slug}'),
                main: main,
                isExpanded: isMainExpanded,
                isMainActiveSelected: isAllSelected,
                onTap: () => onSelectMain(main),
              ),
              AnimatedSize(
                duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
                curve: BuildoraMotion.defaultCurve,
                alignment: Alignment.topCenter,
                child: isMainExpanded
                    ? _ExpandedChildRailGroup(
                        main: main,
                        isAllSelected: isAllSelected,
                        selectedChildSlug: normalizedSelectedChild,
                        onSelectAll: () => onSelectMain(main),
                        onSelectChild: onSelectChild,
                      )
                    : const SizedBox.shrink(),
              ),
              const Divider(
                height: 1,
                thickness: 0.6,
                color: AppColors.border,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MainCategoryRailTile extends StatelessWidget {
  final MainCategoryNode main;
  final bool isExpanded;
  final bool isMainActiveSelected;
  final VoidCallback onTap;

  const _MainCategoryRailTile({
    super.key,
    required this.main,
    required this.isExpanded,
    required this.isMainActiveSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isExpanded
        ? AppColors.brandBlue50.withValues(alpha: 0.72)
        : AppColors.surfaceWhite;

    return Material(
      color: bgColor,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            if (isExpanded)
              Positioned(
                top: 6,
                bottom: 6,
                right: 0,
                child: Container(
                  width: 3.5,
                  decoration: const BoxDecoration(
                    color: AppColors.brandBlue800,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 10, 8, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isExpanded
                              ? AppColors.surfaceWhite
                              : AppColors.surfaceSubtle,
                          borderRadius: AppRadius.mdAll,
                          border: Border.all(
                            color: isExpanded
                                ? AppColors.brandBlue700.withValues(alpha: 0.45)
                                : AppColors.border,
                            width: isExpanded ? 1.2 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: BuildoraNetworkImage.isValidRemoteUrl(main.imageUrl)
                            ? BuildoraNetworkImage(
                                imageUrl: main.imageUrl,
                                fit: BoxFit.cover,
                                fallbackIcon: Icons.apartment_rounded,
                              )
                            : Icon(
                                Icons.apartment_rounded,
                                size: 22,
                                color: isExpanded
                                    ? AppColors.brandBlue800
                                    : AppColors.textSecondary,
                              ),
                      ),
                      Positioned(
                        right: -3,
                        bottom: -3,
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: isExpanded
                                ? AppColors.brandBlue800
                                : AppColors.surfaceWhite,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isExpanded
                                  ? AppColors.brandBlue800
                                  : AppColors.border,
                            ),
                          ),
                          child: Icon(
                            isExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 12,
                            color: isExpanded
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    main.name,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    softWrap: true,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          height: 1.2,
                          color: isExpanded
                              ? AppColors.brandBlue900
                              : AppColors.textSecondary,
                          fontWeight:
                              isExpanded ? FontWeight.w800 : FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpandedChildRailGroup extends StatelessWidget {
  final MainCategoryNode main;
  final bool isAllSelected;
  final String? selectedChildSlug;
  final VoidCallback onSelectAll;
  final ValueChanged<ChildCategoryNode> onSelectChild;

  const _ExpandedChildRailGroup({
    required this.main,
    required this.isAllSelected,
    required this.selectedChildSlug,
    required this.onSelectAll,
    required this.onSelectChild,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.scaffoldBg.withValues(alpha: 0.7),
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ChildRailOptionTile(
            key: Key('cat_nav_all_${main.slug}'),
            label: 'All',
            imageUrl: main.imageUrl,
            isAllTile: true,
            isSelected: isAllSelected,
            onTap: onSelectAll,
          ),
          for (final child in main.childCategories)
            _ChildRailOptionTile(
              key: Key('cat_nav_child_${child.slug}'),
              label: child.name,
              imageUrl: child.imageUrl,
              isAllTile: false,
              isSelected: child.slug.trim().toLowerCase() == selectedChildSlug,
              onTap: () => onSelectChild(child),
            ),
        ],
      ),
    );
  }
}

class _ChildRailOptionTile extends StatelessWidget {
  final String label;
  final String imageUrl;
  final bool isAllTile;
  final bool isSelected;
  final VoidCallback onTap;

  const _ChildRailOptionTile({
    super.key,
    required this.label,
    required this.imageUrl,
    required this.isAllTile,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? AppColors.surfaceWhite
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            if (isSelected)
              Positioned(
                top: 6,
                bottom: 6,
                right: 0,
                child: Container(
                  width: 3.5,
                  decoration: const BoxDecoration(
                    color: AppColors.brandOrange600,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 7, 8, 7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.brandBlue50
                          : AppColors.surfaceWhite,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.brandOrange600
                            : AppColors.border,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: isAllTile
                        ? Icon(
                            Icons.apps_rounded,
                            size: 20,
                            color: isSelected
                                ? AppColors.brandOrange600
                                : AppColors.brandBlue700,
                          )
                        : BuildoraNetworkImage.isValidRemoteUrl(imageUrl)
                            ? BuildoraNetworkImage(
                                imageUrl: imageUrl,
                                fit: BoxFit.cover,
                                fallbackIcon: Icons.category_outlined,
                              )
                            : Icon(
                                Icons.category_outlined,
                                size: 19,
                                color: isSelected
                                    ? AppColors.brandOrange600
                                    : AppColors.textSecondary,
                              ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    softWrap: true,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          height: 1.18,
                          color: isSelected
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w500,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sticky Filter, Sort, 60-Min quick toggle, Product Type pills, and
/// active filter chips bar docked cleanly at the top of the right listing pane.
class CategoryRightToolbar extends StatelessWidget {
  final int activeFilterCount;
  final CatalogSortOption sortOption;
  final bool asapOnly;
  final bool isLoadingFilters;
  final List<ProductTypeNode> productTypes;
  final String? selectedProductTypeSlug;
  final List<ActiveFilterChipItem> activeChips;
  final VoidCallback onTapFilters;
  final VoidCallback onTapSort;
  final ValueChanged<bool> onToggleAsap;
  final ValueChanged<String?> onSelectProductType;
  final ValueChanged<ActiveFilterChipItem> onRemoveChip;
  final VoidCallback onClearAllFilters;

  const CategoryRightToolbar({
    super.key,
    required this.activeFilterCount,
    required this.sortOption,
    required this.asapOnly,
    required this.isLoadingFilters,
    required this.productTypes,
    required this.selectedProductTypeSlug,
    required this.activeChips,
    required this.onTapFilters,
    required this.onTapSort,
    required this.onToggleAsap,
    required this.onSelectProductType,
    required this.onRemoveChip,
    required this.onClearAllFilters,
  });

  @override
  Widget build(BuildContext context) {
    final sortLabel = sortOption == CatalogSortOption.relevance
        ? 'Sort'
        : _compactSortLabel(sortOption);

    return Material(
      color: AppColors.surfaceWhite,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 44,
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 6,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _CompactPillAction(
                    key: const Key('cat_filter_btn'),
                    icon: Icons.tune_rounded,
                    label: 'Filter',
                    badgeCount: activeFilterCount,
                    highlighted: activeFilterCount > 0,
                    isLoading: isLoadingFilters,
                    onTap: onTapFilters,
                  ),
                  const SizedBox(width: 6),
                  _CompactPillAction(
                    key: const Key('cat_sort_btn'),
                    icon: Icons.swap_vert_rounded,
                    label: sortLabel,
                    highlighted: sortOption != CatalogSortOption.relevance,
                    trailingIcon: Icons.keyboard_arrow_down_rounded,
                    onTap: onTapSort,
                  ),
                  const SizedBox(width: 6),
                  _CompactPillAction(
                    key: const Key('cat_asap_btn'),
                    icon: Icons.bolt_rounded,
                    label: '60-Min',
                    highlighted: asapOnly,
                    accentColor: AppColors.brandOrange600,
                    onTap: () => onToggleAsap(!asapOnly),
                  ),
                ],
              ),
            ),
          ),
          if (productTypes.isNotEmpty) ...[
            const Divider(height: 1, color: AppColors.border),
            SizedBox(
              height: 40,
              width: double.infinity,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 5,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ProductTypePill(
                      key: const Key('product_type_all'),
                      label: 'All',
                      selected: selectedProductTypeSlug == null ||
                          selectedProductTypeSlug!.isEmpty,
                      onTap: () => onSelectProductType(null),
                    ),
                    for (final pt in productTypes)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: _ProductTypePill(
                          key: Key('product_type_${pt.slug}'),
                          label: pt.name,
                          selected: selectedProductTypeSlug?.toLowerCase() ==
                              pt.slug.toLowerCase(),
                          onTap: () {
                            final alreadySelected =
                                selectedProductTypeSlug?.toLowerCase() ==
                                    pt.slug.toLowerCase();
                            onSelectProductType(
                              alreadySelected ? null : pt.slug,
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          ActiveFilterChipsBar(
            chips: activeChips,
            onRemoveChip: onRemoveChip,
            onClearAll: onClearAllFilters,
          ),
          const Divider(height: 1, color: AppColors.border),
        ],
      ),
    );
  }

  String _compactSortLabel(CatalogSortOption option) {
    return switch (option) {
      CatalogSortOption.priceLowToHigh => 'Price Low-High',
      CatalogSortOption.priceHighToLow => 'Price High-Low',
      CatalogSortOption.discount => 'Discount',
      CatalogSortOption.latest => 'Newest',
      CatalogSortOption.relevance => 'Sort',
    };
  }
}

class _CompactPillAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final int badgeCount;
  final bool highlighted;
  final bool isLoading;
  final IconData? trailingIcon;
  final Color? accentColor;
  final VoidCallback onTap;

  const _CompactPillAction({
    super.key,
    required this.icon,
    required this.label,
    this.badgeCount = 0,
    this.highlighted = false,
    this.isLoading = false,
    this.trailingIcon,
    this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = accentColor ?? AppColors.brandBlue800;
    return Material(
      color: highlighted
          ? activeColor.withValues(alpha: 0.1)
          : AppColors.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        side: BorderSide(
          color: highlighted ? activeColor : AppColors.border,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: highlighted ? activeColor : AppColors.textPrimary,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: highlighted ? activeColor : AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              if (badgeCount > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
              if (trailingIcon != null) ...[
                const SizedBox(width: 2),
                Icon(
                  trailingIcon,
                  size: 15,
                  color: highlighted ? activeColor : AppColors.textSecondary,
                ),
              ] else if (isLoading && badgeCount == 0) ...[
                const SizedBox(width: 5),
                SizedBox(
                  width: 10,
                  height: 10,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: activeColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductTypePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ProductTypePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandBlue50 : AppColors.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        side: BorderSide(
          color: selected ? AppColors.brandBlue800 : AppColors.border,
          width: selected ? 1.2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color:
                      selected ? AppColors.brandBlue900 : AppColors.textPrimary,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
          ),
        ),
      ),
    );
  }
}

/// Compact selected category summary card shown at the top of the right-side product grid.
class CategorySelectedHeaderStrip extends StatelessWidget {
  final String title;
  final String? parentTitle;
  final String description;
  final int? itemCount;

  const CategorySelectedHeaderStrip({
    super.key,
    required this.title,
    this.parentTitle,
    this.description = '',
    this.itemCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (parentTitle != null && parentTitle!.isNotEmpty)
                      Text(
                        parentTitle!.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              color: AppColors.brandOrange600,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                      ),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ],
                ),
              ),
              if (itemCount != null)
                Container(
                  margin: const EdgeInsets.only(left: AppSpacing.xs),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.brandBlue50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.brandBlue800,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
            ],
          ),
          if (description.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              description.trim(),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Split-pane loading shimmer preserving left category rail + right product grid proportions.
class CategorySplitSkeleton extends StatelessWidget {
  final double railWidth;

  const CategorySplitSkeleton({
    super.key,
    required this.railWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: railWidth,
          color: AppColors.surfaceWhite,
          padding: const EdgeInsets.all(8),
          child: Column(
            children: List.generate(
              5,
              (_) => const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Column(
                  children: [
                    ShimmerBox(width: 42, height: 42),
                    SizedBox(height: 6),
                    ShimmerBox(width: 56, height: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
        const VerticalDivider(width: 1, color: AppColors.border),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ShimmerBox(height: 36),
                const SizedBox(height: AppSpacing.sm),
                const ShimmerBox(height: 54),
                const SizedBox(height: AppSpacing.sm),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth < 250 ? 1 : 2;
                      return GridView.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: AppSpacing.sm,
                          crossAxisSpacing: AppSpacing.sm,
                          childAspectRatio: 0.62,
                        ),
                        itemCount: 4,
                        itemBuilder: (_, __) => const ProductCardSkeleton(),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
