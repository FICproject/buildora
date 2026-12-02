import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../data/models/product_models.dart';
import '../providers/product_providers.dart';
import '../widgets/product_list_card.dart';

class VendorProductsScreen extends ConsumerStatefulWidget {
  const VendorProductsScreen({
    super.key,
    this.initialStatusParam,
    this.initialSearchParam,
    this.initialCategoryParam,
    this.openCreateOnMount = false,
  });

  final String? initialStatusParam;
  final String? initialSearchParam;
  final String? initialCategoryParam;
  final bool openCreateOnMount;

  @override
  ConsumerState<VendorProductsScreen> createState() =>
      _VendorProductsScreenState();
}

class _VendorProductsScreenState extends ConsumerState<VendorProductsScreen> {
  late final TextEditingController _searchController;
  final ScrollController _scrollController = ScrollController();
  bool _didHandleInitialAction = false;

  static const List<ProductDisplayStatus> _filterChips = <ProductDisplayStatus>[
    ProductDisplayStatus.all,
    ProductDisplayStatus.active,
    ProductDisplayStatus.pendingApproval,
    ProductDisplayStatus.draft,
    ProductDisplayStatus.rejected,
    ProductDisplayStatus.inactive,
    ProductDisplayStatus.outOfStock,
    ProductDisplayStatus.suspended,
  ];

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.initialSearchParam ?? '',
    );
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final parsedStatus = widget.initialStatusParam != null &&
              widget.initialStatusParam!.trim().isNotEmpty
          ? ProductDisplayStatus.fromApi(widget.initialStatusParam)
          : null;
      ref.read(productListControllerProvider.notifier).initialize(
            initialStatus: parsedStatus,
            initialSearch: widget.initialSearchParam,
            initialCategory: widget.initialCategoryParam,
          );
      if (widget.openCreateOnMount && !_didHandleInitialAction) {
        _didHandleInitialAction = true;
        context.push(RoutePaths.productCreate);
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      ref.read(productListControllerProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(productListControllerProvider);
    final taxonomyAsync = ref.watch(vendorTaxonomyProvider);

    ref.listen<String?>(
      productListControllerProvider.select((s) => s.feedbackMessage),
      (prev, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(next)),
          );
          ref.read(productListControllerProvider.notifier).clearFeedback();
        }
      },
    );

    final displayedItems = state.sortedItems;

    return VendorShellScaffold(
      currentRoute: RoutePaths.products,
      appBar: AppBar(
        title: Text('Product Catalog (${state.total})'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh products',
            onPressed: state.isRefreshing
                ? null
                : () =>
                    ref.read(productListControllerProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: FilledButton.icon(
              onPressed: () => context.push(RoutePaths.productCreate),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add'),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RoutePaths.productCreate),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_box_outlined),
        label: const Text('Add Product'),
      ),
      body: Column(
        children: <Widget>[
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search by product name, SKU, or brand',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                        .read(productListControllerProvider
                                            .notifier)
                                        .submitSearchImmediately('');
                                    setState(() {});
                                  },
                                )
                              : null,
                          isDense: true,
                          filled: true,
                          fillColor: AppColors.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: AppColors.border),
                          ),
                        ),
                        onChanged: (val) {
                          setState(() {});
                          ref
                              .read(productListControllerProvider.notifier)
                              .setSearchQuery(val);
                        },
                        onSubmitted: (val) => ref
                            .read(productListControllerProvider.notifier)
                            .submitSearchImmediately(val),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    PopupMenuButton<ProductSortOrder>(
                      tooltip: 'Sort products',
                      initialValue: state.sortOrder,
                      icon: const Icon(Icons.sort_rounded),
                      onSelected: (order) => ref
                          .read(productListControllerProvider.notifier)
                          .setSortOrder(order),
                      itemBuilder: (_) => ProductSortOrder.values
                          .map(
                            (order) => PopupMenuItem<ProductSortOrder>(
                              value: order,
                              child: Text(order.label),
                            ),
                          )
                          .toList(),
                    ),
                    IconButton(
                      tooltip: 'Filter by category',
                      icon: Icon(
                        Icons.filter_list_rounded,
                        color: state.selectedCategory != null
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      onPressed: () => _openCategoryFilterSheet(
                        taxonomyAsync.asData?.value.childCategories ??
                            const <ChildCategoryNode>[],
                        state.selectedCategory,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filterChips.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (_, index) {
                      final chip = _filterChips[index];
                      final selected = state.selectedStatus == chip;
                      return ChoiceChip(
                        label: Text(chip.label),
                        selected: selected,
                        selectedColor: AppColors.primarySoft,
                        labelStyle: AppTextStyles.caption.copyWith(
                          color: selected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                        onSelected: (_) => ref
                            .read(productListControllerProvider.notifier)
                            .setStatusFilter(chip),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _buildBody(state, displayedItems),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    dynamic state,
    List<VendorProductModel> displayedItems,
  ) {
    if (state.isLoading && !state.hasLoadedOnce) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.errorMessage != null && displayedItems.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.cloud_off_rounded,
                size: 48,
                color: AppColors.danger,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                state.errorMessage!,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: () =>
                    ref.read(productListControllerProvider.notifier).refresh(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (displayedItems.isEmpty) {
      return RefreshIndicator(
        onRefresh: () =>
            ref.read(productListControllerProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: <Widget>[
            const SizedBox(height: 48),
            const Icon(
              Icons.inventory_2_outlined,
              size: 56,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: AppSpacing.md),
            const Text(
              'No products match your current filter',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              'Add your first product or reset your status and search filters to inspect your catalog.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            Center(
              child: FilledButton.icon(
                onPressed: () => context.push(RoutePaths.productCreate),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Create New Product'),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () =>
          ref.read(productListControllerProvider.notifier).refresh(),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          96,
        ),
        itemCount: displayedItems.length + (state.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= displayedItems.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final item = displayedItems[index];
          return ProductListCard(
            product: item,
            isMutating: state.mutatingProductId == item.id,
            onTap: () => context.push('/products/${item.id}'),
            onEdit: () => context.push('/products/${item.id}/edit'),
            onToggleActive: item.canToggleActive
                ? () => ref
                    .read(productListControllerProvider.notifier)
                    .toggleProductActive(item)
                : null,
            onDelete: () => _confirmDelete(item),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(VendorProductModel product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product?'),
        content: Text(
          'Remove "${product.name}" (SKU: ${product.sku}) from your vendor catalog? Approved storefront listings will also be removed.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref
          .read(productListControllerProvider.notifier)
          .deleteProduct(product.id);
    }
  }

  void _openCategoryFilterSheet(
    List<ChildCategoryNode> categories,
    String? currentCategory,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          children: <Widget>[
            ListTile(
              title: const Text('Filter by Category',
                  style: AppTextStyles.titleMedium),
              trailing: currentCategory != null
                  ? TextButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        ref
                            .read(productListControllerProvider.notifier)
                            .setCategoryFilter(null);
                      },
                      child: const Text('Clear'),
                    )
                  : null,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.apps_rounded),
              title: const Text('All Categories'),
              selected: currentCategory == null,
              onTap: () {
                Navigator.of(ctx).pop();
                ref
                    .read(productListControllerProvider.notifier)
                    .setCategoryFilter(null);
              },
            ),
            for (final cat in categories)
              ListTile(
                title: Text(cat.name),
                subtitle: Text(cat.slug, style: AppTextStyles.caption),
                selected: currentCategory == cat.id ||
                    currentCategory == cat.slug ||
                    currentCategory == cat.name,
                trailing: (currentCategory == cat.id ||
                        currentCategory == cat.slug ||
                        currentCategory == cat.name)
                    ? const Icon(Icons.check_rounded, color: AppColors.primary)
                    : null,
                onTap: () {
                  Navigator.of(ctx).pop();
                  ref
                      .read(productListControllerProvider.notifier)
                      .setCategoryFilter(cat.id);
                },
              ),
          ],
        ),
      ),
    );
  }
}
