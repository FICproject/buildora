import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/product_card.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/storefront_product_grid.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../search/data/models/search_models.dart';
import '../../../search/domain/entities/search_entities.dart';

class BrandItem extends Equatable {
  final String id;
  final String name;
  final String slug;
  final String logoUrl;
  final String description;

  const BrandItem({
    required this.id,
    required this.name,
    required this.slug,
    this.logoUrl = '',
    this.description = '',
  });

  factory BrandItem.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? json['_id'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? id).toString().trim();
    return BrandItem(
      id: id.isNotEmpty ? id : slug,
      name: name,
      slug: slug,
      logoUrl: (json['logo'] ?? json['logoUrl'] ?? json['imageUrl'] ?? '')
          .toString()
          .trim(),
      description: (json['description'] ?? '').toString().trim(),
    );
  }

  @override
  List<Object?> get props => [id, name, slug, logoUrl, description];
}

class BrandsRepository {
  final dynamic _apiClient;
  List<BrandItem>? _cachedBrands;

  BrandsRepository(this._apiClient);

  Future<List<BrandItem>> fetchBrands({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedBrands != null) return _cachedBrands!;
    final raw = await _apiClient.get<dynamic>(ApiEndpoints.brands);
    final list = _extractList(raw, ['brands', 'data', 'items']);
    final parsed = list
        .whereType<Map<String, dynamic>>()
        .where((m) => m['isActive'] != false)
        .map(BrandItem.fromJson)
        .where((b) => b.name.isNotEmpty && b.slug.isNotEmpty)
        .toList();
    _cachedBrands = parsed;
    return parsed;
  }

  Future<List<CatalogProductItem>> fetchBrandProducts(String brandSlug) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.products,
      queryParameters: <String, dynamic>{
        'brand': brandSlug,
        'limit': 48,
      },
    );
    final list = _extractList(raw, ['products', 'data', 'items']);
    final items = <CatalogProductItem>[];
    for (final entry in list) {
      if (entry is Map<String, dynamic>) {
        final item = CatalogProductModel.tryFromJson(entry);
        if (item != null) items.add(item);
      }
    }
    return items;
  }

  List<dynamic> _extractList(dynamic raw, List<String> keys) {
    if (raw is List) return raw;
    if (raw is Map) {
      for (final k in keys) {
        if (raw[k] is List) return raw[k] as List<dynamic>;
      }
      if (raw['data'] is Map) {
        final inner = raw['data'] as Map;
        for (final k in keys) {
          if (inner[k] is List) return inner[k] as List<dynamic>;
        }
      }
    }
    return const [];
  }
}

final brandsRepositoryProvider = Provider<BrandsRepository>(
  (ref) => BrandsRepository(ref.watch(apiClientProvider)),
);

final brandsDirectoryProvider = FutureProvider<List<BrandItem>>(
  (ref) => ref.watch(brandsRepositoryProvider).fetchBrands(),
);

final brandProductsProvider =
    FutureProvider.autoDispose.family<List<CatalogProductItem>, String>(
  (ref, slug) => ref.watch(brandsRepositoryProvider).fetchBrandProducts(slug),
);

/// Authorized Manufacturer Directory & Showcase Screen (`/brands` & `/brands/:slug`),
/// matching Customer Website `BrandsPage.tsx`.
class BrandsScreen extends ConsumerWidget {
  final String? brandSlug;

  const BrandsScreen({super.key, this.brandSlug});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brandsAsync = ref.watch(brandsDirectoryProvider);
    final cleanSlug = (brandSlug ?? '').trim();

    return Scaffold(
      key: Key(
        cleanSlug.isEmpty ? 'brands_directory_screen' : 'brand_detail_$cleanSlug',
      ),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(cleanSlug.isEmpty ? 'Authorized Brands' : 'Brand Catalog'),
        actions: [
          if (cleanSlug.isNotEmpty)
            TextButton(
              onPressed: () => context.go(RouteNames.brands),
              child: const Text('All Brands'),
            ),
        ],
      ),
      body: SafeArea(
        child: brandsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, __) => BuildoraErrorState(
            message: 'Unable to load authorized brands right now.',
            onRetry: () => ref.invalidate(brandsDirectoryProvider),
          ),
          data: (brands) {
            if (cleanSlug.isNotEmpty) {
              final activeBrand = brands.cast<BrandItem?>().firstWhere(
                    (b) =>
                        b?.slug.toLowerCase() == cleanSlug.toLowerCase() ||
                        b?.name.toLowerCase() == cleanSlug.toLowerCase(),
                    orElse: () => BrandItem(
                      id: cleanSlug,
                      name: cleanSlug,
                      slug: cleanSlug,
                    ),
                  )!;
              return _BrandDetailBody(brand: activeBrand);
            }
            return _BrandsDirectoryGrid(brands: brands);
          },
        ),
      ),
    );
  }
}

class _BrandsDirectoryGrid extends StatelessWidget {
  final List<BrandItem> brands;
  const _BrandsDirectoryGrid({required this.brands});

  @override
  Widget build(BuildContext context) {
    if (brands.isEmpty) {
      return const Center(
        child: BuildoraEmptyState(
          icon: Icons.verified_outlined,
          title: 'No Authorized Brands Listed',
          subtitle: 'Verified brand partners will appear here once published.',
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: ResponsiveContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Authorized Manufacturer Directory',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              '100% direct catalogue from primary manufacturing facilities.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.lg),
            LayoutBuilder(
              builder: (_, constraints) {
                final w = constraints.maxWidth;
                final cols = w < 540 ? 2 : (w < 840 ? 3 : 4);
                final tScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: brands.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: AppSpacing.sm,
                    mainAxisSpacing: AppSpacing.sm,
                    childAspectRatio: (0.92 / tScale).clamp(0.68, 0.92),
                  ),
                  itemBuilder: (ctx, idx) {
                    final b = brands[idx];
                    return InkWell(
                      key: Key('brand_card_${b.slug}'),
                      onTap: () => ctx.push(
                        '/brands/${Uri.encodeComponent(b.slug)}',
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
                            Container(
                              width: 52,
                              height: 52,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceSubtle,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: BuildoraNetworkImage.isValidRemoteUrl(
                                b.logoUrl,
                              )
                                  ? BuildoraNetworkImage(
                                      imageUrl: b.logoUrl,
                                      fit: BoxFit.contain,
                                    )
                                  : const Icon(
                                      Icons.business_rounded,
                                      color: AppColors.brandBlue800,
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              b.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (b.description.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                b.description,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandDetailBody extends ConsumerWidget {
  final BrandItem brand;
  const _BrandDetailBody({required this.brand});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(brandProductsProvider(brand.slug));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: ResponsiveContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: AppRadius.xlAll,
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: AppRadius.lgAll,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: BuildoraNetworkImage.isValidRemoteUrl(brand.logoUrl)
                        ? BuildoraNetworkImage(
                            imageUrl: brand.logoUrl,
                            fit: BoxFit.contain,
                          )
                        : const Icon(
                            Icons.business_rounded,
                            size: 32,
                            color: AppColors.brandBlue800,
                          ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.successBg,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 13,
                                color: AppColors.actionGreen,
                              ),
                              SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Authorized Direct Brand Partner',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.actionGreen,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          brand.name,
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w900,
                                  ),
                        ),
                        if (brand.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            brand.description,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            productsAsync.when(
              loading: () => GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 4,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: AppSpacing.sm,
                  mainAxisSpacing: AppSpacing.sm,
                  childAspectRatio: 0.62,
                ),
                itemBuilder: (_, __) => const ProductCardSkeleton(),
              ),
              error: (_, __) => BuildoraErrorState(
                message: 'Could not load materials for ${brand.name}.',
                onRetry: () => ref.invalidate(brandProductsProvider(brand.slug)),
              ),
              data: (products) {
                if (products.isEmpty) {
                  return BuildoraEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No Active ${brand.name} Materials',
                    subtitle:
                        'Materials for ${brand.name} are being restocked at local dark stores.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${brand.name} Materials (${products.length} items)',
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
                        final cardHeight = BuildoraProductCard.preferredGridExtent(
                          cardWidth: cardWidth,
                          textScale: MediaQuery.textScalerOf(context).scale(1.0),
                        );
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: products.length,
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            crossAxisSpacing: AppSpacing.sm,
                            mainAxisSpacing: AppSpacing.sm,
                            mainAxisExtent: cardHeight,
                          ),
                          itemBuilder: (_, idx) {
                            return CatalogProductGridCard(
                              product: products[idx],
                              keyPrefix: 'brand_product_',
                              fallbackRoute:
                                  '/brands/${Uri.encodeComponent(brand.slug)}',
                            );
                          },
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
