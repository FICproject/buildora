import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/search_field.dart';
import '../../../../common/widgets/storefront_product_grid.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../categories/domain/entities/category_entities.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../../filters/presentation/widgets/sort_bottom_sheet.dart';
import '../../../orders/domain/entities/order_entities.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import '../../../search/domain/entities/search_entities.dart';
import '../../../search/presentation/providers/search_providers.dart';
import '../widgets/hierarchical_category_tree_filter.dart';

class _RecentMaterialCategory {
  final String mainSlug;
  final String mainName;
  final String? childSlug;
  final String? childName;

  const _RecentMaterialCategory({
    required this.mainSlug,
    required this.mainName,
    this.childSlug,
    this.childName,
  });

  Map<String, dynamic> toJson() => {
        'mainSlug': mainSlug,
        'mainName': mainName,
        if (childSlug != null) 'childSlug': childSlug,
        if (childName != null) 'childName': childName,
      };

  factory _RecentMaterialCategory.fromJson(Map<String, dynamic> json) {
    return _RecentMaterialCategory(
      mainSlug: (json['mainSlug'] ?? '').toString(),
      mainName: (json['mainName'] ?? '').toString(),
      childSlug: json['childSlug']?.toString(),
      childName: json['childName']?.toString(),
    );
  }
}

/// 3-Stage Material Procurement Flow (`/order-materials`, `/:mainSlug`, `/:mainSlug/:childSlug`),
/// matching Customer Website `OrderMaterialsPage.tsx`.
class OrderMaterialsScreen extends ConsumerStatefulWidget {
  final String? mainSlug;
  final String? childSlug;

  const OrderMaterialsScreen({
    super.key,
    this.mainSlug,
    this.childSlug,
  });

  @override
  ConsumerState<OrderMaterialsScreen> createState() =>
      _OrderMaterialsScreenState();
}

class _OrderMaterialsScreenState extends ConsumerState<OrderMaterialsScreen> {
  static const String _recentCatsPrefKey = 'buildora_om_recent_categories';
  final TextEditingController _searchCtrl = TextEditingController();

  List<_RecentMaterialCategory> _recentCategories = const [];
  List<String> _selectedChildSlugs = const [];
  bool _inStockOnly = false;
  bool _asapOnly = false;
  CatalogSortOption _sortBy = CatalogSortOption.relevance;
  String _searchQuery = '';
  bool _loadingProducts = false;
  String? _productsError;
  List<CatalogProductItem> _products = const [];

  @override
  void initState() {
    super.initState();
    _loadRecentCategories();
    Future.microtask(() async {
      await ref.read(categoriesControllerProvider.notifier).load();
      if (!mounted) return;
      final auth = ref.read(authFoundationProvider);
      if (auth.isAuthenticated &&
          ref.read(customerOrdersProvider).orders.isEmpty) {
        await ref.read(customerOrdersProvider.notifier).loadOrders();
      }
      _syncRouteAndFetch();
    });
  }

  @override
  void didUpdateWidget(covariant OrderMaterialsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mainSlug != widget.mainSlug ||
        oldWidget.childSlug != widget.childSlug) {
      _syncRouteAndFetch();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _loadRecentCategories() {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final raw = prefs.getString(_recentCatsPrefKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      setState(() {
        _recentCategories = decoded
            .whereType<Map>()
            .map(
              (m) => _RecentMaterialCategory.fromJson(
                Map<String, dynamic>.from(m),
              ),
            )
            .where((e) => e.mainSlug.isNotEmpty)
            .take(6)
            .toList();
      });
    } catch (_) {
      // ignore corrupted recent cache
    }
  }

  Future<void> _recordRecentCategory(_RecentMaterialCategory entry) async {
    final next = [
      entry,
      ..._recentCategories.where(
        (e) =>
            !(e.mainSlug == entry.mainSlug && e.childSlug == entry.childSlug),
      ),
    ].take(6).toList();
    setState(() => _recentCategories = next);
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setString(
        _recentCatsPrefKey,
        jsonEncode(next.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      // ignore storage quota errors
    }
  }

  void _syncRouteAndFetch() {
    final mains = ref.read(mainCategoriesProvider);
    MainCategoryNode? selectedMain;
    if (widget.mainSlug != null) {
      for (final m in mains) {
        if (m.slug.toLowerCase() == widget.mainSlug!.toLowerCase()) {
          selectedMain = m;
          break;
        }
      }
    }

    if (selectedMain != null && widget.childSlug != null) {
      ChildCategoryNode? child;
      for (final c in selectedMain.childCategories) {
        if (c.slug.toLowerCase() == widget.childSlug!.toLowerCase()) {
          child = c;
          break;
        }
      }
      _selectedChildSlugs =
          child != null ? [child.slug] : [widget.childSlug!];
      _recordRecentCategory(
        _RecentMaterialCategory(
          mainSlug: selectedMain.slug,
          mainName: selectedMain.name,
          childSlug: child?.slug ?? widget.childSlug,
          childName: child?.name ?? widget.childSlug,
        ),
      );
      _fetchProducts(mainSlug: selectedMain.slug);
    } else if (selectedMain != null) {
      _recordRecentCategory(
        _RecentMaterialCategory(
          mainSlug: selectedMain.slug,
          mainName: selectedMain.name,
        ),
      );
      setState(() {
        _products = const [];
        _selectedChildSlugs = const [];
      });
    } else if (_searchQuery.isNotEmpty) {
      _fetchProducts();
    } else {
      setState(() {
        _products = const [];
        _selectedChildSlugs = const [];
      });
    }
  }

  Future<void> _fetchProducts({String? mainSlug}) async {
    setState(() {
      _loadingProducts = true;
      _productsError = null;
    });
    try {
      final filters = ActiveCatalogFilters(
        mainCategorySlug: mainSlug,
        categorySlug:
            _selectedChildSlugs.length == 1 ? _selectedChildSlugs.first : null,
        selectedChildCategories:
            _selectedChildSlugs.length > 1 ? _selectedChildSlugs : const [],
        searchQuery: _searchQuery.isNotEmpty ? _searchQuery : null,
        inStockOnly: _inStockOnly,
        asapOnly: _asapOnly,
        sortBy: _sortBy,
      );
      final res =
          await ref.read(searchRepositoryProvider).searchAndFilterProducts(
                filters: filters,
                page: 1,
                limit: 48,
              );
      if (!mounted) return;
      setState(() {
        _products = res.items;
        _loadingProducts = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingProducts = false;
        _productsError = 'Could not load materials right now.';
      });
    }
  }

  Future<void> _handleQuickReorder(OrderItemSnapshot item) async {
    final res = await ref.read(cartProvider.notifier).addItem(
          CartAddRequest(
            productId: item.productId,
            variantId: item.variantId,
            quantity: item.quantity > 0 ? item.quantity : 1,
            expectedUnitPrice: item.unitPrice,
            name: item.name,
            slug: item.productId,
            brand: item.brand,
            imageUrl: item.imageUrl,
            unit: item.unit,
            price: item.unitPrice,
            mrp: item.mrp > 0 ? item.mrp : item.unitPrice,
            gstRate: item.gstRate,
            rewardPointsPerUnit: item.rewardPointsPerUnit,
            vendorId: item.vendorId,
            vendorName: item.vendorName,
            variantName: item.variantLabel,
          ),
        );
    if (!mounted) return;
    BuildoraFeedback.showSnackbar(
      context,
      message: res.success
          ? '${item.name} reordered to cart.'
          : (res.message ?? 'Could not reorder item.'),
      tone: res.success ? BuildoraFeedbackTone.success : BuildoraFeedbackTone.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final catState = ref.watch(categoriesControllerProvider);
    final mains = catState.mainCategories.where((m) => m.isActive).toList();
    final ordersState = ref.watch(customerOrdersProvider);

    MainCategoryNode? selectedMain;
    if (widget.mainSlug != null) {
      for (final m in mains) {
        if (m.slug.toLowerCase() == widget.mainSlug!.toLowerCase()) {
          selectedMain = m;
          break;
        }
      }
    }

    ChildCategoryNode? selectedChild;
    if (selectedMain != null && widget.childSlug != null) {
      for (final c in selectedMain.childCategories) {
        if (c.slug.toLowerCase() == widget.childSlug!.toLowerCase()) {
          selectedChild = c;
          break;
        }
      }
    }

    // Popular Material shortcuts (up to 6 active child categories with products)
    final popularChildren = <({MainCategoryNode main, ChildCategoryNode child})>[];
    for (final m in mains) {
      for (final c in m.childCategories) {
        if (c.isActive && popularChildren.length < 6) {
          popularChildren.add((main: m, child: c));
        }
      }
    }

    // Quick reorder unique past order items
    final quickReorderItems = <OrderItemSnapshot>[];
    final seenReorderIds = <String>{};
    for (final ord in ordersState.orders) {
      for (final it in ord.items) {
        if (seenReorderIds.add('${it.productId}:${it.variantId ?? ''}')) {
          quickReorderItems.add(it);
          if (quickReorderItems.length >= 4) break;
        }
      }
      if (quickReorderItems.length >= 4) break;
    }

    final isStage3 = selectedMain != null && widget.childSlug != null;
    final isStage2 = selectedMain != null && widget.childSlug == null;
    final isLandingSearch =
        selectedMain == null && _searchQuery.trim().isNotEmpty;

    return Scaffold(
      key: const Key('order_materials_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(
          isStage3
              ? (selectedChild?.name ?? widget.childSlug!)
              : isStage2
                  ? selectedMain.name
                  : 'Order Materials',
        ),
        actions: [
          if (selectedMain != null)
            TextButton(
              onPressed: () => context.go(RouteNames.orderMaterials),
              child: const Text('All Materials'),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ResponsiveContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header + Search + Popular Materials chips
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: AppRadius.xlAll,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (selectedMain != null)
                        Wrap(
                          spacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            InkWell(
                              onTap: () =>
                                  context.go(RouteNames.orderMaterials),
                              child: const Text(
                                'Order Materials',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brandBlue800,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: AppColors.textMuted,
                            ),
                            InkWell(
                              onTap: () => context.go(
                                '/order-materials/${Uri.encodeComponent(selectedMain!.slug)}',
                              ),
                              child: Text(
                                selectedMain.name,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brandBlue800,
                                ),
                              ),
                            ),
                            if (selectedChild != null) ...[
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: AppColors.textMuted,
                              ),
                              Text(
                                selectedChild.name,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      if (selectedMain != null)
                        const SizedBox(height: AppSpacing.sm),
                      BuildoraSearchField(
                        key: const Key('order_materials_search_field'),
                        controller: _searchCtrl,
                        hintText:
                            'Search cement, steel, tiles, pipes or SKUs...',
                        onSubmitted: (val) {
                          setState(() => _searchQuery = val.trim());
                          _fetchProducts(mainSlug: selectedMain?.slug);
                        },
                        onClear: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                          _syncRouteAndFetch();
                        },
                      ),
                      if (popularChildren.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.auto_awesome_rounded,
                                size: 14,
                                color: AppColors.brandOrange500,
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                'Popular:',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              for (final p in popularChildren)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ActionChip(
                                    label: Text(
                                      p.child.name,
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    onPressed: () => context.push(
                                      '/order-materials/${Uri.encodeComponent(p.main.slug)}/${Uri.encodeComponent(p.child.slug)}',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                if (catState.isLoading && mains.isEmpty)
                  const Center(child: CircularProgressIndicator())
                else if (isLandingSearch) ...[
                  _buildProductSection(
                    title: 'Search Results for "$_searchQuery"',
                    fallbackRoute: RouteNames.orderMaterials,
                  ),
                ] else if (isStage3) ...[
                  HierarchicalCategoryTreeFilter(
                    mainCategory: selectedMain,
                    selectedChildSlugs: _selectedChildSlugs,
                    onChanged: (next) {
                      setState(() => _selectedChildSlugs = next);
                      _fetchProducts(mainSlug: selectedMain!.slug);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _buildQuickTogglesRow(selectedMain.slug),
                  const SizedBox(height: AppSpacing.md),
                  _buildProductSection(
                    title: selectedChild?.name ?? widget.childSlug!,
                    fallbackRoute:
                        '/order-materials/${Uri.encodeComponent(selectedMain.slug)}/${Uri.encodeComponent(widget.childSlug!)}',
                  ),
                ] else if (isStage2) ...[
                  Text(
                    'Select Material Category under ${selectedMain.name}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _buildChildCategoriesGrid(
                    selectedMain,
                    selectedMain.childCategories
                        .where((c) => c.isActive)
                        .toList(),
                  ),
                ] else ...[
                  Text(
                    'Browse by Main Material Category',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _buildMainCategoriesGrid(mains),
                  if (_recentCategories.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Recently Visited Categories',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: _recentCategories.map((rc) {
                        return ActionChip(
                          avatar: const Icon(Icons.history_rounded, size: 15),
                          label: Text(
                            rc.childName ?? rc.mainName,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () {
                            final path = rc.childSlug != null
                                ? '/order-materials/${Uri.encodeComponent(rc.mainSlug)}/${Uri.encodeComponent(rc.childSlug!)}'
                                : '/order-materials/${Uri.encodeComponent(rc.mainSlug)}';
                            context.push(path);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  if (quickReorderItems.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Quick Reorder From Past Orders',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ...quickReorderItems.map((it) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWhite,
                          borderRadius: AppRadius.lgAll,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    it.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'Qty: ${it.quantity} • ${AppConstants.formatInr(it.unitPrice)}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              key: Key('quick_reorder_${it.productId}'),
                              onPressed: () => _handleQuickReorder(it),
                              child: const Text(
                                'Reorder',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickTogglesRow(String mainSlug) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilterChip(
          key: const Key('om_quick_asap60'),
          avatar: const Icon(Icons.bolt_rounded, size: 15),
          label: const Text('60-Min Delivery'),
          selected: _asapOnly,
          onSelected: (val) {
            setState(() => _asapOnly = val);
            _fetchProducts(mainSlug: mainSlug);
          },
        ),
        FilterChip(
          key: const Key('om_quick_instock'),
          avatar: const Icon(Icons.check_circle_outline_rounded, size: 15),
          label: const Text('In Stock'),
          selected: _inStockOnly,
          onSelected: (val) {
            setState(() => _inStockOnly = val);
            _fetchProducts(mainSlug: mainSlug);
          },
        ),
        ActionChip(
          key: const Key('om_sort_btn'),
          avatar: const Icon(Icons.swap_vert_rounded, size: 15),
          label: Text(
            _sortBy == CatalogSortOption.relevance ? 'Sort' : _sortBy.label,
          ),
          onPressed: () {
            SortBottomSheet.show(
              context,
              selectedOption: _sortBy,
              onSelect: (opt) {
                setState(() => _sortBy = opt);
                _fetchProducts(mainSlug: mainSlug);
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildMainCategoriesGrid(List<MainCategoryNode> mains) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final cols = constraints.maxWidth < 360 ? 2 : (constraints.maxWidth < 680 ? 2 : 4);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: mains.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: AppSpacing.sm,
            mainAxisSpacing: AppSpacing.sm,
            childAspectRatio: 1.05,
          ),
          itemBuilder: (ctx, idx) {
            final m = mains[idx];
            return InkWell(
              key: Key('om_main_cat_${m.slug}'),
              onTap: () => ctx.push(
                '/order-materials/${Uri.encodeComponent(m.slug)}',
              ),
              borderRadius: AppRadius.xlAll,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: AppRadius.xlAll,
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppShadows.card,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: BuildoraNetworkImage.isValidRemoteUrl(m.imageUrl)
                          ? BuildoraNetworkImage(
                              imageUrl: m.imageUrl,
                              fit: BoxFit.contain,
                            )
                          : const Icon(
                              Icons.category_outlined,
                              size: 30,
                              color: AppColors.brandBlue800,
                            ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      m.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${m.childCategories.length} categories',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildChildCategoriesGrid(
    MainCategoryNode mainCat,
    List<ChildCategoryNode> children,
  ) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final cols = constraints.maxWidth < 360 ? 2 : (constraints.maxWidth < 680 ? 2 : 4);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: children.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: AppSpacing.sm,
            mainAxisSpacing: AppSpacing.sm,
            childAspectRatio: 1.05,
          ),
          itemBuilder: (ctx, idx) {
            final c = children[idx];
            return InkWell(
              key: Key('om_child_cat_${c.slug}'),
              onTap: () => ctx.push(
                '/order-materials/${Uri.encodeComponent(mainCat.slug)}/${Uri.encodeComponent(c.slug)}',
              ),
              borderRadius: AppRadius.xlAll,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: AppRadius.xlAll,
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppShadows.card,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: BuildoraNetworkImage.isValidRemoteUrl(c.imageUrl)
                          ? BuildoraNetworkImage(
                              imageUrl: c.imageUrl,
                              fit: BoxFit.contain,
                            )
                          : const Icon(
                              Icons.inventory_2_outlined,
                              size: 28,
                              color: AppColors.brandBlue800,
                            ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      c.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (c.productCount > 0)
                      Text(
                        '${c.productCount} items',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildProductSection({
    required String title,
    required String fallbackRoute,
  }) {
    if (_loadingProducts) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_productsError != null) {
      return BuildoraErrorState(
        message: _productsError!,
        onRetry: _syncRouteAndFetch,
      );
    }
    if (_products.isEmpty) {
      return const BuildoraEmptyState(
        icon: Icons.inventory_2_outlined,
        title: 'No Matching Materials',
        subtitle:
            'Try clearing active filters or selecting another category from the hierarchy tree.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$title (${_products.length})',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (_, constraints) {
            final w = constraints.maxWidth;
            final cols = w < 350 ? 1 : (w < 680 ? 2 : 3);
            final cardWidth = (w - (cols - 1) * AppSpacing.sm) / cols;
            final tScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
            final cardHeight = (cardWidth / 1.45) + (216.0 * tScale);
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _products.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: AppSpacing.sm,
                mainAxisSpacing: AppSpacing.sm,
                mainAxisExtent: cardHeight,
              ),
              itemBuilder: (_, idx) => CatalogProductGridCard(
                product: _products[idx],
                keyPrefix: 'om_product_',
                fallbackRoute: fallbackRoute,
              ),
            );
          },
        ),
      ],
    );
  }
}
