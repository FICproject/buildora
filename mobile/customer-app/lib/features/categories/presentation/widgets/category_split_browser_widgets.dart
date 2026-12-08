import 'package:flutter/material.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../../filters/presentation/widgets/active_filter_chips_bar.dart';
import '../../domain/entities/category_entities.dart';
import '../providers/category_providers.dart';

/// Two-level category navigation rail on the left side of the split-pane browser:
/// - State 1 ([CategoryLeftNavMode.mainSelection]): displays a pinned "Category" heading
///   and the list of active Main Categories (without child categories).
/// - State 2 & 3 ([CategoryLeftNavMode.childSelection]): displays the tappable "Category"
///   switcher heading at top, the selected Main Category header directly below it,
///   and ONLY that Main Category's configured Child Categories.
class CategorySplitLeftNavRail extends StatelessWidget {
  final List<MainCategoryNode> mainCategories;
  final String? selectedMainSlug;
  final String? selectedChildSlug;
  final CategoryLeftNavMode leftNavMode;
  final double width;
  final bool showAllRootOption;
  final String allRootLabel;
  final IconData allRootIcon;
  final VoidCallback? onSelectAllRoot;
  final VoidCallback onTapCategoryHeading;
  final ValueChanged<MainCategoryNode> onSelectMain;
  final VoidCallback onSelectActiveMainAll;
  final ValueChanged<ChildCategoryNode> onSelectChild;
  final ScrollController? controller;

  const CategorySplitLeftNavRail({
    super.key,
    required this.mainCategories,
    this.selectedMainSlug,
    required this.selectedChildSlug,
    required this.leftNavMode,
    required this.width,
    this.showAllRootOption = false,
    this.allRootLabel = 'All',
    this.allRootIcon = Icons.apps_rounded,
    this.onSelectAllRoot,
    required this.onTapCategoryHeading,
    required this.onSelectMain,
    required this.onSelectActiveMainAll,
    required this.onSelectChild,
    this.controller,
  });

  MainCategoryNode? _findActiveMain(String normalizedSelectedMain) {
    if (normalizedSelectedMain.isEmpty) {
      return mainCategories.isNotEmpty ? mainCategories.first : null;
    }
    for (final main in mainCategories) {
      if (main.slug.trim().toLowerCase() == normalizedSelectedMain) {
        return main;
      }
    }
    return mainCategories.isNotEmpty ? mainCategories.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final normalizedSelectedMain = (selectedMainSlug ?? '').trim().toLowerCase();
    final normalizedSelectedChild = selectedChildSlug?.trim().toLowerCase();
    final activeMain = _findActiveMain(normalizedSelectedMain);
    final isMainSelectionMode =
        leftNavMode == CategoryLeftNavMode.mainSelection;
    final isViewingAllInMain =
        normalizedSelectedChild == null || normalizedSelectedChild.isEmpty;
    final totalMainItems =
        mainCategories.length + (showAllRootOption ? 1 : 0);

    return Container(
      key: const Key('category_split_left_rail'),
      width: width,
      decoration: const BoxDecoration(
        color: AppColors.surfaceWhite,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CategoryHeadingHeader(
            key: const Key('split_left_category_heading'),
            isMainSelectionMode: isMainSelectionMode,
            onTap: onTapCategoryHeading,
          ),
          if (!isMainSelectionMode && activeMain != null)
            _SelectedMainHeaderTile(
              key: Key('split_active_main_header_${activeMain.slug}'),
              main: activeMain,
              isAllSelected: isViewingAllInMain,
              onTap: onSelectActiveMainAll,
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              child: isMainSelectionMode
                  ? ListView.separated(
                      key: const ValueKey<String>('rail_main_list'),
                      controller: controller,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      itemCount: totalMainItems,
                      separatorBuilder: (_, __) => const Divider(
                        height: 1,
                        thickness: 0.6,
                        color: AppColors.border,
                      ),
                      itemBuilder: (context, index) {
                        if (showAllRootOption && index == 0) {
                          return _AllRootRailTile(
                            key: const Key('split_left_all_root'),
                            label: allRootLabel,
                            icon: allRootIcon,
                            isSelected: normalizedSelectedMain.isEmpty,
                            onTap: onSelectAllRoot ?? () {},
                          );
                        }
                        final mainIndex =
                            index - (showAllRootOption ? 1 : 0);
                        final main = mainCategories[mainIndex];
                        final isSelected = normalizedSelectedMain.isNotEmpty &&
                            main.slug.trim().toLowerCase() ==
                                normalizedSelectedMain;
                        return _MainCategoryRailTile(
                          key: Key('split_main_cat_${main.slug}'),
                          main: main,
                          isSelected: isSelected,
                          onTap: () => onSelectMain(main),
                        );
                      },
                    )
                  : activeMain == null || activeMain.childCategories.isEmpty
                      ? ListView(
                          key: const ValueKey<String>('rail_child_empty'),
                          controller: controller,
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          children: [
                            Text(
                              'No sub-categories',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: AppColors.textMuted),
                            ),
                          ],
                        )
                      : ListView.separated(
                          key: ValueKey<String>(
                            'rail_child_list_${activeMain.slug}',
                          ),
                          controller: controller,
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          itemCount: activeMain.childCategories.length,
                          separatorBuilder: (_, __) => const Divider(
                            height: 1,
                            thickness: 0.5,
                            color: AppColors.border,
                          ),
                          itemBuilder: (context, index) {
                            final child = activeMain.childCategories[index];
                            final isSelected =
                                child.slug.trim().toLowerCase() ==
                                    normalizedSelectedChild;
                            return _ChildRailOptionTile(
                              key: Key('cat_nav_child_${child.slug}'),
                              label: child.name,
                              imageUrl: child.imageUrl,
                              isSelected: isSelected,
                              onTap: () => onSelectChild(child),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryHeadingHeader extends StatelessWidget {
  final bool isMainSelectionMode;
  final VoidCallback onTap;

  const _CategoryHeadingHeader({
    super.key,
    required this.isMainSelectionMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isMainSelectionMode
          ? AppColors.brandBlue50
          : AppColors.surfaceSubtle,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.border),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isMainSelectionMode
                    ? Icons.grid_view_rounded
                    : Icons.chevron_left_rounded,
                size: isMainSelectionMode ? 14 : 16,
                color: AppColors.brandBlue800,
              ),
              const SizedBox(width: 2),
              Flexible(
                child: Text(
                  'Category',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontSize: 11.5,
                        color: AppColors.brandBlue900,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedMainHeaderTile extends StatelessWidget {
  final MainCategoryNode main;
  final bool isAllSelected;
  final VoidCallback onTap;

  const _SelectedMainHeaderTile({
    super.key,
    required this.main,
    required this.isAllSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isAllSelected
          ? AppColors.brandBlue50.withValues(alpha: 0.72)
          : AppColors.surfaceWhite,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: const BorderSide(color: AppColors.border),
              right: isAllSelected
                  ? const BorderSide(color: AppColors.brandBlue800, width: 3)
                  : BorderSide.none,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: AppRadius.smAll,
                  border: Border.all(
                    color: AppColors.brandBlue700.withValues(alpha: 0.45),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: BuildoraNetworkImage.isValidRemoteUrl(main.imageUrl)
                    ? BuildoraNetworkImage(
                        imageUrl: main.imageUrl,
                        fit: BoxFit.cover,
                        fallbackIcon: Icons.apartment_rounded,
                      )
                    : const Icon(
                        Icons.apartment_rounded,
                        size: 18,
                        color: AppColors.brandBlue800,
                      ),
              ),
              const SizedBox(height: 4),
              Text(
                main.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      height: 1.15,
                      color: AppColors.brandBlue900,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllRootRailTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _AllRootRailTile({
    super.key,
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected
        ? AppColors.brandBlue50.withValues(alpha: 0.72)
        : AppColors.surfaceWhite;

    return Material(
      color: bgColor,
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
                    color: AppColors.brandBlue800,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 10, 8, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.surfaceWhite
                          : AppColors.surfaceSubtle,
                      borderRadius: AppRadius.mdAll,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.brandBlue700.withValues(alpha: 0.55)
                            : AppColors.border,
                        width: isSelected ? 1.4 : 1,
                      ),
                    ),
                    child: Icon(
                      icon,
                      size: 21,
                      color: isSelected
                          ? AppColors.brandBlue800
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          height: 1.2,
                          color: isSelected
                              ? AppColors.brandBlue900
                              : AppColors.textSecondary,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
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

class _MainCategoryRailTile extends StatelessWidget {
  final MainCategoryNode main;
  final bool isSelected;
  final VoidCallback onTap;

  const _MainCategoryRailTile({
    super.key,
    required this.main,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected
        ? AppColors.brandBlue50.withValues(alpha: 0.72)
        : AppColors.surfaceWhite;

    return Material(
      color: bgColor,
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
                    color: AppColors.brandBlue800,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 10, 8, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.surfaceWhite
                          : AppColors.surfaceSubtle,
                      borderRadius: AppRadius.mdAll,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.brandBlue700.withValues(alpha: 0.55)
                            : AppColors.border,
                        width: isSelected ? 1.4 : 1,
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
                            color: isSelected
                                ? AppColors.brandBlue800
                                : AppColors.textSecondary,
                          ),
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
                          color: isSelected
                              ? AppColors.brandBlue900
                              : AppColors.textSecondary,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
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

class _ChildRailOptionTile extends StatelessWidget {
  final String label;
  final String imageUrl;
  final bool isSelected;
  final VoidCallback onTap;

  const _ChildRailOptionTile({
    super.key,
    required this.label,
    required this.imageUrl,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? AppColors.brandOrange50.withValues(alpha: 0.45)
          : AppColors.surfaceWhite,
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
              padding: const EdgeInsets.fromLTRB(6, 8, 8, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.brandBlue50
                          : AppColors.surfaceSubtle,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.brandOrange600
                            : AppColors.border,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: BuildoraNetworkImage.isValidRemoteUrl(imageUrl)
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

/// Sticky Filter trigger pill, optional Product Type pills, and
/// active filter chips bar docked cleanly at the top of the right listing pane.
class CategoryRightToolbar extends StatelessWidget {
  final int activeFilterCount;
  final bool isLoadingFilters;
  final List<ProductTypeNode> productTypes;
  final String? selectedProductTypeSlug;
  final String? activeCollectionLabel;
  final VoidCallback? onClearCollection;
  final List<ActiveFilterChipItem> activeChips;
  final VoidCallback onTapFilters;
  final ValueChanged<String?> onSelectProductType;
  final ValueChanged<ActiveFilterChipItem> onRemoveChip;
  final VoidCallback onClearAllFilters;

  const CategoryRightToolbar({
    super.key,
    required this.activeFilterCount,
    required this.isLoadingFilters,
    required this.productTypes,
    required this.selectedProductTypeSlug,
    this.activeCollectionLabel,
    this.onClearCollection,
    required this.activeChips,
    required this.onTapFilters,
    required this.onSelectProductType,
    required this.onRemoveChip,
    required this.onClearAllFilters,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 44,
            width: double.infinity,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 6,
            ),
            child: _CompactPillAction(
              key: const Key('cat_filter_btn'),
              icon: Icons.tune_rounded,
              label: 'Filter',
              badgeCount: activeFilterCount,
              highlighted: activeFilterCount > 0,
              isLoading: isLoadingFilters,
              onTap: onTapFilters,
            ),
          ),
          if (activeCollectionLabel != null &&
              activeCollectionLabel!.trim().isNotEmpty &&
              onClearCollection != null) ...[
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
                      key: const Key('collection_switch_all'),
                      label: 'All Launches',
                      selected: false,
                      onTap: onClearCollection!,
                    ),
                    const SizedBox(width: 6),
                    _ProductTypePill(
                      key: const Key('collection_active_pill'),
                      label: activeCollectionLabel!,
                      selected: true,
                      onTap: onClearCollection!,
                    ),
                  ],
                ),
              ),
            ),
          ],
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
}

class _CompactPillAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final int badgeCount;
  final bool highlighted;
  final bool isLoading;
  final VoidCallback onTap;

  const _CompactPillAction({
    super.key,
    required this.icon,
    required this.label,
    this.badgeCount = 0,
    this.highlighted = false,
    this.isLoading = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const activeColor = AppColors.brandBlue800;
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
              if (isLoading && badgeCount == 0) ...[
                const SizedBox(width: 5),
                const SizedBox(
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
