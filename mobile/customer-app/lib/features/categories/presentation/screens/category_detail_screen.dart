import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/section_header.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/category_entities.dart';
import '../../domain/repositories/categories_repository.dart';
import '../providers/category_providers.dart';
import '../widgets/category_widgets.dart';

/// Category landing screen for `/categories/:slug` resolving both MAIN categories
/// (listing active Child Categories) and CHILD categories (listing active Product Types
/// and linking directly to the filtered product catalogue).
class CategoryDetailScreen extends ConsumerWidget {
  final String slugOrId;

  const CategoryDetailScreen({
    super.key,
    required this.slugOrId,
  });

  void _navigateToProducts(
    BuildContext context,
    CategoryListingContext listingContext,
  ) {
    context.push(
      listingContext.buildRouteLocation(),
      extra: listingContext,
    );
  }

  Future<void> _refreshDetail(WidgetRef ref) async {
    ref.read(categoriesRepositoryProvider).clearCache();
    ref.invalidate(categoryDetailProvider(slugOrId));
    await ref.read(categoryDetailProvider(slugOrId).future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncDetail = ref.watch(categoryDetailProvider(slugOrId));

    return Scaffold(
      key: Key('category_detail_screen_$slugOrId'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(RouteNames.categories);
            }
          },
        ),
        title: Text(
          asyncDetail.value?.name.isNotEmpty == true
              ? asyncDetail.value!.name
              : 'Category',
        ),
        actions: [
          IconButton(
            tooltip: 'All Categories',
            icon: const Icon(Icons.grid_view_rounded),
            onPressed: () => context.go(RouteNames.categories),
          ),
        ],
      ),
      body: asyncDetail.when(
        loading: () => const _CategoryDetailSkeleton(),
        error: (error, _) {
          if (error is CategoryUnavailableException) {
            return _UnavailableCategoryView(
              slugOrId: error.slugOrId,
              message: error.message,
              onBrowseCategories: () => context.go(RouteNames.categories),
              onRetry: () => _refreshDetail(ref),
            );
          }
          return BuildoraErrorState(
            message: 'Unable to load category details right now.',
            onRetry: () => _refreshDetail(ref),
          );
        },
        data: (detail) => _CategoryDetailContent(
          detail: detail,
          onRefresh: () => _refreshDetail(ref),
          onOpenParentMain: (main) =>
              context.push('/categories/${Uri.encodeComponent(main.slug)}'),
          onOpenChild: (child) =>
              context.push('/categories/${Uri.encodeComponent(child.slug)}'),
          onSelectProductType: (pt) {
            final child = detail.childCategory;
            final listing = CategoryListingContext(
              level: CategoryHierarchyLevel.productType,
              categoryId: child?.id ?? pt.childCategoryId,
              categorySlug: child?.slug ?? pt.categorySlug,
              categoryName: pt.name,
              mainCategoryId: child?.mainCategoryId ?? detail.mainCategory?.id,
              mainCategorySlug:
                  child?.mainCategorySlug ?? detail.mainCategory?.slug,
              mainCategoryName:
                  child?.mainCategoryName ?? detail.mainCategory?.name,
              parentCategoryId: child?.id,
              parentCategorySlug: child?.slug,
              parentCategoryName: child?.name,
              productTypeId: pt.id,
              productTypeSlug: pt.slug,
              productTypeName: pt.name,
              productCount: pt.productCount,
            );
            _navigateToProducts(context, listing);
          },
          onBrowseAllProducts: () {
            if (detail.level == CategoryHierarchyLevel.main) {
              final main = detail.mainCategory;
              _navigateToProducts(
                context,
                CategoryListingContext(
                  level: CategoryHierarchyLevel.main,
                  categoryId: main?.id ?? detail.id,
                  categorySlug: main?.slug ?? detail.slug,
                  categoryName: detail.name,
                  mainCategoryId: main?.id ?? detail.id,
                  mainCategorySlug: main?.slug ?? detail.slug,
                  mainCategoryName: detail.name,
                  productCount: detail.resolvedProductCount,
                ),
              );
            } else {
              final child = detail.childCategory;
              _navigateToProducts(
                context,
                CategoryListingContext(
                  level: CategoryHierarchyLevel.child,
                  categoryId: child?.id ?? detail.id,
                  categorySlug: child?.slug ?? detail.slug,
                  categoryName: detail.name,
                  mainCategoryId:
                      child?.mainCategoryId ?? detail.mainCategory?.id,
                  mainCategorySlug:
                      child?.mainCategorySlug ?? detail.mainCategory?.slug,
                  mainCategoryName:
                      child?.mainCategoryName ?? detail.mainCategory?.name,
                  parentCategoryId:
                      child?.mainCategoryId ?? detail.mainCategory?.id,
                  parentCategorySlug:
                      child?.mainCategorySlug ?? detail.mainCategory?.slug,
                  parentCategoryName:
                      child?.mainCategoryName ?? detail.mainCategory?.name,
                  productCount: detail.resolvedProductCount,
                ),
              );
            }
          },
        ),
      ),
    );
  }
}

class _CategoryDetailContent extends StatelessWidget {
  final CategoryDetailResult detail;
  final Future<void> Function() onRefresh;
  final ValueChanged<MainCategoryNode> onOpenParentMain;
  final ValueChanged<ChildCategoryNode> onOpenChild;
  final ValueChanged<ProductTypeNode> onSelectProductType;
  final VoidCallback onBrowseAllProducts;

  const _CategoryDetailContent({
    required this.detail,
    required this.onRefresh,
    required this.onOpenParentMain,
    required this.onOpenChild,
    required this.onSelectProductType,
    required this.onBrowseAllProducts,
  });

  @override
  Widget build(BuildContext context) {
    final parentMain = detail.level == CategoryHierarchyLevel.child
        ? detail.mainCategory
        : null;

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: AppColors.brandBlue800,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(AppSpacing.md),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _HierarchyBreadcrumbBar(
                    parentMain: parentMain,
                    currentName: detail.name,
                    onTapCategories: () => context.go(RouteNames.categories),
                    onTapParentMain: parentMain == null
                        ? null
                        : () => onOpenParentMain(parentMain),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _CategoryHeroCard(
                    detail: detail,
                    onBrowseProducts: onBrowseAllProducts,
                  ),
                ],
              ),
            ),
          ),
          if (detail.level == CategoryHierarchyLevel.main) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              sliver: SliverToBoxAdapter(
                child: BuildoraSectionHeader(
                  title: 'Categories in ${detail.name}',
                  subtitle: detail.childCategories.isNotEmpty
                      ? '${detail.childCategories.length} active categories'
                      : null,
                ),
              ),
            ),
            if (detail.childCategories.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: BuildoraEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No Child Categories Available',
                    subtitle:
                        'You can still browse products directly under this department.',
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount:
                        AppDimensions.productGridCrossAxisCount(context),
                    mainAxisSpacing: AppSpacing.sm,
                    crossAxisSpacing: AppSpacing.sm,
                    childAspectRatio: 0.9,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final child = detail.childCategories[index];
                      return ChildCategoryGridCard(
                        category: child,
                        animationIndex: index,
                        onTap: () => onOpenChild(child),
                      );
                    },
                    childCount: detail.childCategories.length,
                  ),
                ),
              ),
          ] else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (detail.productTypes.isNotEmpty) ...[
                      BuildoraSectionHeader(
                        title: 'Product Types',
                        subtitle:
                            'Select a specific material type or browse all ${detail.name}',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ProductTypeChipGrid(
                        productTypes: detail.productTypes,
                        onSelect: onSelectProductType,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ] else ...[
                      const BuildoraEmptyState(
                        icon: Icons.layers_clear_outlined,
                        title: 'Direct Material Category',
                        subtitle:
                            'Browse all available SKUs in this category directly in our catalogue.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    BuildoraPrimaryButton(
                      key: Key('browse_all_${detail.slug}'),
                      label: 'Browse All ${detail.name}',
                      leadingIcon: Icons.storefront_outlined,
                      onPressed: onBrowseAllProducts,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HierarchyBreadcrumbBar extends StatelessWidget {
  final MainCategoryNode? parentMain;
  final String currentName;
  final VoidCallback onTapCategories;
  final VoidCallback? onTapParentMain;

  const _HierarchyBreadcrumbBar({
    required this.parentMain,
    required this.currentName,
    required this.onTapCategories,
    this.onTapParentMain,
  });

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        );

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: [
        InkWell(
          onTap: onTapCategories,
          borderRadius: AppRadius.smAll,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
            child: Text(
              'Categories',
              style: textStyle?.copyWith(color: AppColors.brandBlue700),
            ),
          ),
        ),
        const Icon(Icons.chevron_right_rounded,
            size: 16, color: AppColors.textMuted),
        if (parentMain != null) ...[
          InkWell(
            key: Key('breadcrumb_main_${parentMain!.slug}'),
            onTap: onTapParentMain,
            borderRadius: AppRadius.smAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
              child: Text(
                parentMain!.name,
                style: textStyle?.copyWith(color: AppColors.brandBlue700),
              ),
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: AppColors.textMuted,
          ),
        ],
        Text(
          currentName,
          style: textStyle?.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _CategoryHeroCard extends StatelessWidget {
  final CategoryDetailResult detail;
  final VoidCallback onBrowseProducts;

  const _CategoryHeroCard({
    required this.detail,
    required this.onBrowseProducts,
  });

  @override
  Widget build(BuildContext context) {
    final count = detail.resolvedProductCount;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AppColors.brandBlue50,
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: BuildoraNetworkImage.isValidRemoteUrl(detail.imageUrl)
                    ? BuildoraNetworkImage(
                        imageUrl: detail.imageUrl,
                        fit: BoxFit.cover,
                        fallbackIcon: Icons.category_outlined,
                      )
                    : const Icon(
                        Icons.category_outlined,
                        size: 32,
                        color: AppColors.brandBlue700,
                      ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.level == CategoryHierarchyLevel.main
                          ? 'MAIN DEPARTMENT'
                          : 'CATEGORY',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.brandOrange600,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      detail.name,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    if (count > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        '$count ${count == 1 ? 'product' : 'products'} available',
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: AppColors.brandBlue700,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (detail.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              detail.description,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          BuildoraOutlinedButton(
            key: Key('hero_browse_products_${detail.slug}'),
            label: 'View Catalogue Products',
            onPressed: onBrowseProducts,
          ),
        ],
      ),
    );
  }
}

class _UnavailableCategoryView extends StatelessWidget {
  final String slugOrId;
  final String message;
  final VoidCallback onBrowseCategories;
  final VoidCallback onRetry;

  const _UnavailableCategoryView({
    required this.slugOrId,
    required this.message,
    required this.onBrowseCategories,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BuildoraEmptyState(
              icon: Icons.visibility_off_outlined,
              title: 'Category Unavailable',
              subtitle: message.isNotEmpty
                  ? message
                  : 'Category "$slugOrId" is currently inactive or unavailable.',
            ),
            const SizedBox(height: AppSpacing.md),
            BuildoraPrimaryButton(
              label: 'Browse All Categories',
              onPressed: onBrowseCategories,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraTextButton(
              label: 'Try Again',
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryDetailSkeleton extends StatelessWidget {
  const _CategoryDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ShimmerBox(width: 180, height: 16),
          const SizedBox(height: AppSpacing.md),
          const ShimmerBox(height: 152),
          const SizedBox(height: AppSpacing.lg),
          const ShimmerBox(width: 150, height: 18),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 0.9,
              ),
              itemCount: 4,
              itemBuilder: (_, __) => const ShimmerBox(height: 120),
            ),
          ),
        ],
      ),
    );
  }
}
