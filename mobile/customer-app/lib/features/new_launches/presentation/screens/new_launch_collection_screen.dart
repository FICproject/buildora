import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/storefront_product_grid.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../providers/new_launches_providers.dart';

/// Filterable, sortable, and paginated promotional New Launch collection screen
/// (`RouteNames.newLaunchBySlug`).
class NewLaunchCollectionScreen extends ConsumerStatefulWidget {
  final String slug;

  const NewLaunchCollectionScreen({super.key, required this.slug});

  @override
  ConsumerState<NewLaunchCollectionScreen> createState() =>
      _NewLaunchCollectionScreenState();
}

class _NewLaunchCollectionScreenState
    extends ConsumerState<NewLaunchCollectionScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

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

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: ResponsiveContainer(
        maxWidth: 840,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search inside collection...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: AppRadius.mdAll,
                      ),
                    ),
                    onSubmitted: notifier.setSearchQuery,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                DropdownButton<String>(
                  value: viewState.sortBy,
                  items: const [
                    DropdownMenuItem(
                        value: 'relevance', child: Text('Relevance')),
                    DropdownMenuItem(
                        value: 'price-low', child: Text('Price: Low')),
                    DropdownMenuItem(
                        value: 'price-high', child: Text('Price: High')),
                  ],
                  onChanged: (v) {
                    if (v != null) notifier.setSortBy(v);
                  },
                ),
              ],
            ),
            if (viewState.shortcuts.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in viewState.shortcuts)
                    FilterChip(
                      label: Text(s.label),
                      selected: viewState.selectedShortcutSlug == s.slug,
                      onSelected: (_) => notifier.selectShortcut(s.slug),
                    ),
                ],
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
