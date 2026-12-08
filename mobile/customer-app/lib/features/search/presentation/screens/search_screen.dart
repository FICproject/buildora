import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/search_field.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../providers/search_providers.dart';

/// Dedicated mobile Search screen featuring autofocused input, local Recent Searches,
/// debounced backend autocomplete suggestions across products, categories, types & brands.
class SearchScreen extends ConsumerStatefulWidget {
  final String? initialQuery;

  const SearchScreen({super.key, this.initialQuery});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final initial = (widget.initialQuery ?? '').trim();
    _controller = TextEditingController(text: initial);
    if (initial.isNotEmpty) {
      Future.microtask(
        () => ref
            .read(searchSuggestionsProvider.notifier)
            .onQueryChanged(initial),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submitSearchQuery(String rawQuery) async {
    final clean = rawQuery.trim();
    if (clean.isEmpty) return;
    await ref.read(recentSearchProvider.notifier).addTerm(clean);
    if (!mounted) return;
    context.push(
      Uri(
        path: RouteNames.productListing,
        queryParameters: {'search': clean, 'name': '"$clean"'},
      ).toString(),
    );
  }

  Future<void> _confirmClearRecentSearches() async {
    final confirmed = await BuildoraFeedback.showConfirmDialog(
      context: context,
      title: 'Clear Recent Searches',
      message: 'Remove all saved recent search terms from this device?',
      confirmLabel: 'Clear All',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await ref.read(recentSearchProvider.notifier).clearAll();
  }

  @override
  Widget build(BuildContext context) {
    final recentSearches = ref.watch(recentSearchProvider);
    final suggestionsState = ref.watch(searchSuggestionsProvider);
    final activeText = _controller.text.trim();

    return Scaffold(
      key: const Key('search_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceWhite,
        titleSpacing: 0,
        leading: IconButton(
          key: const Key('search_back_button'),
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            FocusManager.instance.primaryFocus?.unfocus();
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(RouteNames.home);
            }
          },
        ),
        title: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.md),
          child: BuildoraSearchField(
            key: const Key('search_screen_input'),
            controller: _controller,
            hintText: 'Search construction materials, brands and products...',
            autofocus: true,
            onChanged: (val) {
              setState(() {});
              ref.read(searchSuggestionsProvider.notifier).onQueryChanged(val);
            },
            onSubmitted: _submitSearchQuery,
            onClear: () {
              setState(() {});
              ref.read(searchSuggestionsProvider.notifier).clear();
            },
          ),
        ),
      ),
      body: Column(
        children: [
          if (suggestionsState.isLoading && activeText.isNotEmpty)
            const LinearProgressIndicator(
              minHeight: 2,
              color: AppColors.brandOrange500,
              backgroundColor: AppColors.brandOrange50,
            ),
          Expanded(
            child: activeText.isEmpty
                ? _buildEmptyQueryView(recentSearches)
                : _buildSuggestionsView(activeText, suggestionsState),
          ),
        ],
      ),
    );
  }

  static const List<String> _popularTerms = [
    'Cement',
    'Wires',
    'CPVC Pipes',
    'Waterproofing',
    'Vitrified Tiles',
    'Marine Plywood',
    'Interior Paint',
    'Power Tools',
  ];

  Widget _buildEmptyQueryView(List<String> recentSearches) {
    final exploreCats = ref.watch(
      homeProvider.select((s) => s.exploreCategories.data),
    );
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (recentSearches.isNotEmpty) ...[
          Row(
            children: [
              const Icon(
                Icons.history_rounded,
                size: 18,
                color: AppColors.brandBlue700,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Recent Searches',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              TextButton(
                key: const Key('recent_search_clear_all'),
                onPressed: _confirmClearRecentSearches,
                child: const Text('Clear All'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: recentSearches.map((term) {
              return InputChip(
                key: Key('recent_term_$term'),
                avatar: const Icon(Icons.history_rounded, size: 15),
                label: Text(term),
                backgroundColor: AppColors.surfaceWhite,
                side: const BorderSide(color: AppColors.border),
                onPressed: () {
                  _controller.text = term;
                  _controller.selection =
                      TextSelection.collapsed(offset: term.length);
                  setState(() {});
                  _submitSearchQuery(term);
                },
                onDeleted: () =>
                    ref.read(recentSearchProvider.notifier).removeTerm(term),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
        ] else
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.md),
            child: BuildoraEmptyState(
              icon: Icons.search_rounded,
              title: 'Find Construction Materials',
              subtitle:
                  'Search by product name, brand, category, product type, or SKU code.',
            ),
          ),
        // Popular Searches matching SmartSearchBar.tsx
        Row(
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              size: 17,
              color: AppColors.brandOrange500,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              'Popular Searches',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          key: const Key('search_popular_terms'),
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: _popularTerms.map((term) {
            return ActionChip(
              key: Key('popular_term_$term'),
              label: Text(term),
              onPressed: () {
                _controller.text = term;
                setState(() {});
                _submitSearchQuery(term);
              },
            );
          }).toList(),
        ),
        if (exploreCats.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Shop by Category',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => context.push(RouteNames.productListing),
                child: const Text('View All →'),
              ),
            ],
          ),
          Wrap(
            key: const Key('search_shop_by_category'),
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: exploreCats.take(6).map((c) {
              return ActionChip(
                avatar: const Icon(Icons.category_outlined, size: 15),
                label: Text(c.name),
                onPressed: () => context.push(
                  '/categories/${Uri.encodeComponent(c.slug)}',
                ),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        InkWell(
          key: const Key('search_new_launches_banner'),
          onTap: () => context.push(RouteNames.newLaunches),
          borderRadius: AppRadius.lgAll,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.brandOrange50,
              borderRadius: AppRadius.lgAll,
              border: Border.all(
                color: AppColors.brandOrange500.withValues(alpha: 0.35),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.new_releases_outlined, color: AppColors.brandOrange600),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Newly Launched Materials — Explore latest catalog arrivals',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppColors.brandOrange600),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.brandBlue50,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.brandBlue100),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.tips_and_updates_outlined,
                color: AppColors.brandBlue700,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'Tip: Search SKU codes, grades (OPC 53, Fe550D), brands, or product types directly.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.brandBlue900,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSuggestionsView(
    String activeText,
    SearchSuggestionsState state,
  ) {
    final bundle = state.bundle;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        BuildoraFadeIn(
          duration: BuildoraMotion.fast,
          child: Card(
            elevation: 0,
            color: AppColors.brandBlue50,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.mdAll,
              side: const BorderSide(color: AppColors.brandBlue100),
            ),
            child: ListTile(
              key: const Key('search_submit_query_tile'),
              leading: const Icon(
                Icons.search_rounded,
                color: AppColors.brandBlue800,
              ),
              title: Text(
                'Search all results for "$activeText"',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppColors.brandBlue900,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              trailing: const Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.brandBlue800,
              ),
              onTap: () => _submitSearchQuery(activeText),
            ),
          ),
        ),
        if (state.errorMessage != null && !state.hasResults) ...[
          const SizedBox(height: AppSpacing.md),
          BuildoraErrorState(
            message: 'Could not load suggestions right now.',
            onRetry: () => ref.read(searchSuggestionsProvider.notifier).retry(),
          ),
        ],
        if (!state.isLoading &&
            state.errorMessage == null &&
            bundle != null &&
            bundle.isEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          BuildoraEmptyState(
            icon: Icons.search_off_rounded,
            title: 'No Instant Suggestions',
            subtitle:
                'Tap "Search all results" above to check the complete catalogue for "$activeText".',
          ),
        ],
        if (bundle != null) ...[
          if (bundle.categories.isNotEmpty) ...[
            const _SectionLabel(title: 'Matching Categories'),
            for (final cat in bundle.categories)
              ListTile(
                key: Key('suggestion_cat_${cat.slug}'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: _LeadingThumb(
                  imageUrl: cat.imageUrl,
                  fallbackIcon: Icons.category_outlined,
                ),
                title: Text(cat.name),
                subtitle: const Text('Category'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  await ref
                      .read(recentSearchProvider.notifier)
                      .addTerm(cat.name);
                  if (!mounted) return;
                  context.push(
                    Uri(
                      path: RouteNames.productListing,
                      queryParameters: {
                        'category': cat.slug,
                        'name': cat.name,
                      },
                    ).toString(),
                  );
                },
              ),
          ],
          if (bundle.productTypes.isNotEmpty) ...[
            const _SectionLabel(title: 'Product Types'),
            for (final pt in bundle.productTypes)
              ListTile(
                key: Key('suggestion_type_${pt.slug}'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const CircleAvatar(
                  backgroundColor: AppColors.brandOrange50,
                  child: Icon(
                    Icons.layers_outlined,
                    size: 18,
                    color: AppColors.brandOrange600,
                  ),
                ),
                title: Text(pt.name),
                subtitle: pt.childCategoryName.isNotEmpty
                    ? Text(pt.childCategoryName)
                    : const Text('Product Type'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  await ref
                      .read(recentSearchProvider.notifier)
                      .addTerm(pt.name);
                  if (!mounted) return;
                  context.push(
                    Uri(
                      path: RouteNames.productListing,
                      queryParameters: {
                        if (pt.categorySlug.isNotEmpty)
                          'category': pt.categorySlug,
                        'productType': pt.slug,
                        'name': pt.name,
                      },
                    ).toString(),
                  );
                },
              ),
          ],
          if (bundle.brands.isNotEmpty) ...[
            const _SectionLabel(title: 'Matching Brands'),
            for (final brand in bundle.brands)
              ListTile(
                key: Key('suggestion_brand_${brand.slug}'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: _LeadingThumb(
                  imageUrl: brand.logoUrl,
                  fallbackIcon: Icons.verified_outlined,
                ),
                title: Text(brand.name),
                subtitle: const Text('Brand'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  await ref
                      .read(recentSearchProvider.notifier)
                      .addTerm(brand.name);
                  if (!mounted) return;
                  context.push(
                    Uri(
                      path: RouteNames.productListing,
                      queryParameters: {
                        'brand': brand.name,
                        'name': brand.name,
                      },
                    ).toString(),
                  );
                },
              ),
          ],
          if (bundle.products.isNotEmpty) ...[
            const _SectionLabel(title: 'Matching Products'),
            for (final prod in bundle.products)
              ListTile(
                key: Key('suggestion_prod_${prod.id}'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: _LeadingThumb(
                  imageUrl: prod.imageUrl,
                  fallbackIcon: Icons.inventory_2_outlined,
                ),
                title: Text(
                  prod.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    if (prod.brand.isNotEmpty) prod.brand,
                    '₹${prod.price.round()}',
                  ].join(' • '),
                ),
                trailing: const Icon(Icons.arrow_outward_rounded, size: 18),
                onTap: () async {
                  await ref
                      .read(recentSearchProvider.notifier)
                      .addTerm(prod.name);
                  if (!mounted) return;
                  context.push('/products/${Uri.encodeComponent(prod.slug)}');
                },
              ),
          ],
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String title;
  const _SectionLabel({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
      ),
    );
  }
}

class _LeadingThumb extends StatelessWidget {
  final String imageUrl;
  final IconData fallbackIcon;

  const _LeadingThumb({
    required this.imageUrl,
    required this.fallbackIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: AppRadius.smAll,
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: BuildoraNetworkImage.isValidRemoteUrl(imageUrl)
          ? BuildoraNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              fallbackIcon: fallbackIcon,
            )
          : Icon(fallbackIcon, color: AppColors.brandBlue700, size: 20),
    );
  }
}
