import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../common/widgets/storefront_product_grid.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../filters/presentation/widgets/filter_bottom_sheet.dart';
import '../../../filters/presentation/widgets/sort_bottom_sheet.dart';
import '../providers/new_launches_providers.dart';

/// Filterable, sortable, and paginated promotional New Launch collection screen
/// (`RouteNames.newLaunchBySlug` & `/:childSlug`), aligned with Website `NewLaunchesPage.tsx`.
class NewLaunchCollectionScreen extends ConsumerStatefulWidget {
  final String slug;
  final String? initialChildSlug;

  const NewLaunchCollectionScreen({
    super.key,
    required this.slug,
    this.initialChildSlug,
  });

  @override
  ConsumerState<NewLaunchCollectionScreen> createState() =>
      _NewLaunchCollectionScreenState();
}

class _NewLaunchCollectionScreenState
    extends ConsumerState<NewLaunchCollectionScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialChildSlug != null &&
        widget.initialChildSlug!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(newLaunchCollectionDetailProvider(widget.slug).notifier)
            .setInitialChildSlugIfNeeded(widget.initialChildSlug);
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewState = ref.watch(newLaunchCollectionDetailProvider(widget.slug));
    final notifier =
        ref.read(newLaunchCollectionDetailProvider(widget.slug).notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text(viewState.collection?.title ?? 'New Launch Collection'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => notifier.load(reset: true),
          child: _buildBody(context, viewState, notifier),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    NewLaunchCollectionViewState viewState,
    NewLaunchCollectionDetailNotifier notifier,
  ) {
    if (viewState.isLoading && viewState.collection == null) {
      return ListView.builder(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: 3,
        itemBuilder: (_, __) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: ShimmerBox(height: 120, borderRadius: AppRadius.lgAll),
        ),
      );
    }

    if (viewState.errorMessage != null && viewState.collection == null) {
      return BuildoraErrorState(
        message: viewState.errorMessage!,
        onRetry: () => notifier.load(reset: true),
      );
    }

    final col = viewState.collection;
    final activeShortcut = viewState.activeShortcut;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: ResponsiveContainer(
        maxWidth: 840,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Horizontal collection switcher
            if (viewState.collections.isNotEmpty) ...[
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        key: const Key('collection_switch_all'),
                        label: const Text('All Launches'),
                        onPressed: () => context.go(RouteNames.newLaunches),
                      ),
                    ),
                    for (final c in viewState.collections)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          key: Key('collection_switch_${c.slug}'),
                          label: Text(c.title),
                          selected: c.slug == widget.slug,
                          onSelected: (_) {
                            if (c.slug != widget.slug) {
                              context.pushReplacement(
                                  RouteNames.newLaunchBySlug(c.slug));
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],

            if (col != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.brandBlue900, AppColors.brandBlue700],
                  ),
                  borderRadius: AppRadius.xlAll,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (col.badgeText.isNotEmpty) ...[
                      StatusBadge(
                        label: col.badgeText,
                        tone: StatusBadgeTone.orange,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    Text(
                      col.title,
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: AppColors.surfaceWhite,
                              ),
                    ),
                    if (col.description.isNotEmpty || col.subtitle.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          col.description.isNotEmpty
                              ? col.description
                              : col.subtitle,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.brandBlue100,
                                  ),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.md),

            // Search inside collection + quick sort/filter toolbar
            TextField(
              key: const Key('collection_search_input'),
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search inside collection...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: viewState.searchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          notifier.setSearchQuery('');
                        },
                      )
                    : null,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: AppRadius.mdAll,
                ),
              ),
              onSubmitted: notifier.setSearchQuery,
            ),
            const SizedBox(height: AppSpacing.sm),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  key: const Key('collection_filter_btn'),
                  avatar: const Icon(Icons.tune_rounded, size: 16),
                  label: Text(
                    viewState.activeFilters.activeFilterCount > 0
                        ? 'Filters (${viewState.activeFilters.activeFilterCount})'
                        : 'Filters',
                  ),
                  onPressed: () async {
                    final cfg = await notifier.resolveFilterConfig();
                    if (!context.mounted) return;
                    FilterBottomSheet.show(
                      context,
                      initialFilters: viewState.activeFilters,
                      filterConfig: cfg ?? viewState.filterConfig,
                      onApply: notifier.applyFilters,
                    );
                  },
                ),
                ActionChip(
                  key: const Key('collection_sort_btn'),
                  avatar: const Icon(Icons.swap_vert_rounded, size: 16),
                  label:
                      Text('Sort: ${viewState.activeFilters.sortBy.label}'),
                  onPressed: () {
                    SortBottomSheet.show(
                      context,
                      selectedOption: viewState.activeFilters.sortBy,
                      onSelect: notifier.setSortOption,
                    );
                  },
                ),
                FilterChip(
                  key: const Key('collection_asap_chip'),
                  label: const Text('60-Min Delivery'),
                  selected: viewState.activeFilters.asapOnly,
                  onSelected: (_) => notifier.toggleAsapOnly(),
                ),
                FilterChip(
                  key: const Key('collection_instock_chip'),
                  label: const Text('In Stock'),
                  selected: viewState.activeFilters.inStockOnly,
                  onSelected: (_) => notifier.toggleInStockOnly(),
                ),
              ],
            ),

            // Category shortcuts + direct link to full category listing
            if (viewState.shortcuts.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    key: const Key('collection_shortcut_all'),
                    label: Text(
                      col != null ? 'All in ${col.title}' : 'All',
                    ),
                    selected: viewState.selectedShortcutSlug == null,
                    onSelected: (_) => notifier.selectShortcut(null),
                  ),
                  for (final s in viewState.shortcuts)
                    FilterChip(
                      key: Key('collection_shortcut_${s.slug}'),
                      label: Text(s.label),
                      selected: viewState.selectedShortcutSlug == s.slug,
                      onSelected: (_) => notifier.selectShortcut(s.slug),
                    ),
                ],
              ),
              if (activeShortcut != null &&
                  activeShortcut.categoryGroupSlug != null &&
                  activeShortcut.childCategorySlug != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('collection_open_full_catalog_link'),
                      onPressed: () => context.push(
                        RouteNames.categoryByChild(
                          activeShortcut.categoryGroupSlug!,
                          activeShortcut.childCategorySlug!,
                        ),
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                      label: Text(
                        'Open full ${activeShortcut.childCategoryName ?? activeShortcut.label} catalog',
                      ),
                    ),
                  ),
                ),
            ],

            if (viewState.availableBrands.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final brand in viewState.availableBrands)
                    FilterChip(
                      label: Text(brand),
                      selected: viewState.selectedBrands.contains(brand),
                      onSelected: (_) => notifier.toggleBrand(brand),
                    ),
                ],
              ),
            ],

            const SizedBox(height: AppSpacing.md),
            if (viewState.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (viewState.products.isEmpty)
              BuildoraEmptyState(
                icon: Icons.inventory_2_outlined,
                title: 'No Matching Launch Products',
                subtitle: 'Try clearing filters or browsing all collections.',
                actionLabel: 'Clear Filters',
                onAction: () {
                  _searchCtrl.clear();
                  notifier.clearFilters();
                },
              )
            else ...[
              StorefrontProductGrid(
                products: viewState.products,
                fallbackRoute: RouteNames.newLaunchBySlug(widget.slug),
              ),
              if (viewState.hasMore)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: Center(
                    child: OutlinedButton(
                      onPressed:
                          viewState.isLoadingMore ? null : notifier.loadMore,
                      child: Text(viewState.isLoadingMore
                          ? 'Loading...'
                          : 'Load More Products'),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: AppSpacing.md),
            Center(
              child: TextButton(
                onPressed: () => context.go(RouteNames.newLaunches),
                child: const Text('All New Launch Campaigns'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
