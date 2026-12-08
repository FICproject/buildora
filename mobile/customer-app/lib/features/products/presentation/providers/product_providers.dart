import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../providers/core_providers.dart';
import '../../../filters/presentation/providers/filter_providers.dart';
import '../../../search/domain/entities/search_entities.dart';
import '../../data/datasources/product_remote_datasource.dart';
import '../../data/repositories/product_repository_impl.dart';
import '../../domain/entities/product_entities.dart';
import '../../domain/repositories/product_repository.dart';

final productRemoteDataSourceProvider =
    Provider<ProductRemoteDataSource>((ref) {
  return ProductRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepositoryImpl(
    remoteDataSource: ref.watch(productRemoteDataSourceProvider),
  );
});

/// Reuses Phase 6 `catalogListingProvider` without duplicating product listing state.
final productListingProvider = catalogListingProvider;

/// Preserves customer-selected product attribute options across navigation and refreshes.
class ProductSelectionMemoryNotifier
    extends Notifier<Map<String, Map<String, String>>> {
  @override
  Map<String, Map<String, String>> build() => const {};

  Map<String, String>? readFor(String key) => state[key.trim().toLowerCase()];

  void saveFor(List<String> keys, Map<String, String> attrs) {
    if (attrs.isEmpty) return;
    final next = Map<String, Map<String, String>>.from(state);
    final snapshot = Map<String, String>.unmodifiable(attrs);
    for (final raw in keys) {
      final clean = raw.trim().toLowerCase();
      if (clean.isNotEmpty) {
        next[clean] = snapshot;
      }
    }
    state = next;
  }
}

final productSelectionMemoryProvider = NotifierProvider<
    ProductSelectionMemoryNotifier, Map<String, Map<String, String>>>(
  ProductSelectionMemoryNotifier.new,
);

/// Complete state for a live Product Details screen.
class ProductDetailsViewState {
  final ProductDetail? product;
  final Map<String, String> selectedAttributes;
  final ProductVariantItem? selectedVariant;
  final int activeImageIndex;
  final List<CatalogProductItem> relatedProducts;
  final bool isLoadingRelated;
  final String? relatedError;
  final bool isLoading;
  final bool isUnavailable;
  final String? errorMessage;

  const ProductDetailsViewState({
    this.product,
    this.selectedAttributes = const {},
    this.selectedVariant,
    this.activeImageIndex = 0,
    this.relatedProducts = const [],
    this.isLoadingRelated = false,
    this.relatedError,
    this.isLoading = false,
    this.isUnavailable = false,
    this.errorMessage,
  });

  double get effectivePrice => selectedVariant?.price ?? product?.price ?? 0;

  double get effectiveMrp => selectedVariant?.mrp ?? product?.mrp ?? 0;

  int get effectiveDiscount {
    final p = effectivePrice;
    final m = effectiveMrp;
    if (m > p && m > 0) {
      return (((m - p) / m) * 100).round();
    }
    return 0;
  }

  String get effectiveSku {
    final vSku = selectedVariant?.sku.trim() ?? '';
    if (vSku.isNotEmpty) return vSku;
    return product?.sku ?? '';
  }

  String get effectiveUnit {
    final vUnit = selectedVariant?.unit.trim() ?? '';
    if (vUnit.isNotEmpty) return vUnit;
    final vName = selectedVariant?.name.trim() ?? '';
    if (vName.isNotEmpty) return vName;
    return product?.unit ?? '';
  }

  bool get hasMissingRequiredAttributes {
    final prod = product;
    if (prod == null) return false;
    for (final attr in prod.attributes) {
      if (!attr.required || attr.options.isEmpty) continue;
      final selectedVal = selectedAttributes[attr.name]?.trim() ?? '';
      if (selectedVal.isEmpty) return true;
      final matchesOption = attr.options.any(
        (o) => o.value.toLowerCase() == selectedVal.toLowerCase(),
      );
      if (!matchesOption) return true;
    }
    return false;
  }

  ProductAvailabilityStatus get availabilityStatus {
    final prod = product;
    if (prod == null) return ProductAvailabilityStatus.unavailable;
    if (hasMissingRequiredAttributes) {
      return ProductAvailabilityStatus.unavailable;
    }
    return prod.resolveAvailability(selectedVariant);
  }

  int get effectiveAvailableStock {
    final prod = product;
    if (prod == null) return 0;
    if (selectedVariant != null && selectedVariant!.stock != null) {
      return selectedVariant!.stock!.clamp(0, 999999);
    }
    return prod.availableStock;
  }

  int get effectiveMinOrderQty => selectedVariant?.moq ?? product?.moq ?? 1;

  int get effectiveRewardPointsPerUnit =>
      selectedVariant?.rewardPointsPerUnit ??
      product?.rewardPointsPerUnit ??
      0;

  bool get isVariantCombinationUnavailable {
    final prod = product;
    if (prod == null || prod.variants.isEmpty) return false;
    return selectedVariant == null || !selectedVariant!.isCombinable;
  }

  List<String> get galleryImages => product?.imageUrls ?? const [];

  ProductDetailsViewState copyWith({
    ProductDetail? product,
    Map<String, String>? selectedAttributes,
    ProductVariantItem? selectedVariant,
    bool clearSelectedVariant = false,
    int? activeImageIndex,
    List<CatalogProductItem>? relatedProducts,
    bool? isLoadingRelated,
    String? relatedError,
    bool clearRelatedError = false,
    bool? isLoading,
    bool? isUnavailable,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ProductDetailsViewState(
      product: product ?? this.product,
      selectedAttributes: selectedAttributes ?? this.selectedAttributes,
      selectedVariant: clearSelectedVariant
          ? null
          : (selectedVariant ?? this.selectedVariant),
      activeImageIndex: activeImageIndex ?? this.activeImageIndex,
      relatedProducts: relatedProducts ?? this.relatedProducts,
      isLoadingRelated: isLoadingRelated ?? this.isLoadingRelated,
      relatedError:
          clearRelatedError ? null : (relatedError ?? this.relatedError),
      isLoading: isLoading ?? this.isLoading,
      isUnavailable: isUnavailable ?? this.isUnavailable,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages product detail fetch, variant resolution, gallery index, and non-blocking related products.
class ProductDetailsController extends Notifier<ProductDetailsViewState> {
  final String idOrSlug;
  CancelToken? _detailCancelToken;
  CancelToken? _relatedCancelToken;

  ProductDetailsController(this.idOrSlug);

  @override
  ProductDetailsViewState build() {
    ref.onDispose(() {
      _detailCancelToken?.cancel('ProductDetailsController disposed');
      _relatedCancelToken?.cancel('ProductDetailsController disposed');
    });
    ref.listen<(String, String)>(
      appShellProvider.select((s) => (s.pincode, s.city)),
      (prev, next) {
        if (prev != next && state.product != null) {
          unawaited(refresh());
        }
      },
    );
    Future.microtask(() => load());
    return const ProductDetailsViewState(isLoading: true);
  }

  Future<void> load({bool forceRefresh = false}) async {
    _detailCancelToken?.cancel('Superseded PDP detail load');
    _relatedCancelToken?.cancel('Superseded related load');
    final detailToken = CancelToken();
    _detailCancelToken = detailToken;

    state = state.copyWith(
      isLoading: true,
      isUnavailable: false,
      clearError: true,
    );

    try {
      final repo = ref.read(productRepositoryProvider);
      final activePincode = ref.read(appShellProvider).pincode;
      final prod = repo is ProductRepositoryImpl
          ? await repo.loadProductDetailForPincode(
              idOrSlug,
              pincode: activePincode,
              forceRefresh: forceRefresh,
              cancelToken: detailToken,
            )
          : await repo.loadProductDetail(
              idOrSlug,
              forceRefresh: forceRefresh,
              cancelToken: detailToken,
            );
      if (detailToken.isCancelled) return;

      final memory = ref.read(productSelectionMemoryProvider.notifier);
      final savedAttrs = state.selectedAttributes.isNotEmpty
          ? state.selectedAttributes
          : (memory.readFor(idOrSlug) ??
              memory.readFor(prod.id) ??
              memory.readFor(prod.slug));

      final initAttrs = <String, String>{};
      final preferredVariant = prod.findPreferredInitialVariant();

      if (prod.attributes.isNotEmpty) {
        for (final attr in prod.attributes) {
          if (attr.options.isEmpty) continue;
          final savedVal = savedAttrs?[attr.name];
          if (savedVal != null &&
              attr.options.any(
                  (o) => o.value.toLowerCase() == savedVal.toLowerCase())) {
            final exactOpt = attr.options.firstWhere(
              (o) => o.value.toLowerCase() == savedVal.toLowerCase(),
            );
            initAttrs[attr.name] = exactOpt.value;
          } else if (preferredVariant != null &&
              preferredVariant.attributes[attr.name] != null) {
            initAttrs[attr.name] = preferredVariant.attributes[attr.name]!;
          } else {
            initAttrs[attr.name] = attr.options.first.value;
          }
        }
      } else if (preferredVariant != null &&
          preferredVariant.attributes.isNotEmpty) {
        initAttrs.addAll(preferredVariant.attributes);
      }

      ProductVariantItem? initialVariant;
      if (initAttrs.isNotEmpty) {
        initialVariant = prod.findExactVariantForAttributes(initAttrs) ??
            prod.findBestVariantForAttributes(initAttrs) ??
            preferredVariant;
        if (initialVariant != null && initialVariant.attributes.isNotEmpty) {
          for (final entry in initialVariant.attributes.entries) {
            initAttrs[entry.key] = entry.value;
          }
        }
      } else {
        initialVariant = preferredVariant;
      }

      if (initAttrs.isNotEmpty) {
        memory.saveFor([idOrSlug, prod.id, prod.slug], initAttrs);
      }

      var initialImgIdx = 0;
      if (initialVariant != null && initialVariant.imageUrl.isNotEmpty) {
        final idx = prod.imageUrls.indexOf(initialVariant.imageUrl);
        if (idx >= 0) initialImgIdx = idx;
      }

      state = ProductDetailsViewState(
        product: prod,
        selectedAttributes: initAttrs,
        selectedVariant: initialVariant,
        activeImageIndex: initialImgIdx,
        isLoading: false,
        isLoadingRelated: prod.childCategorySlug.isNotEmpty,
      );

      if (prod.childCategorySlug.isNotEmpty) {
        unawaited(_loadRelated(prod));
      }
    } on ProductUnavailableException catch (e) {
      if (detailToken.isCancelled) return;
      state = ProductDetailsViewState(
        isLoading: false,
        isUnavailable: true,
        errorMessage: e.message,
      );
    } catch (e) {
      if (detailToken.isCancelled) return;
      state = ProductDetailsViewState(
        product: state.product,
        selectedAttributes: state.selectedAttributes,
        selectedVariant: state.selectedVariant,
        activeImageIndex: state.activeImageIndex,
        relatedProducts: state.relatedProducts,
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> _loadRelated(ProductDetail prod) async {
    final token = CancelToken();
    _relatedCancelToken = token;
    try {
      final related =
          await ref.read(productRepositoryProvider).loadRelatedProducts(
                categorySlug: prod.childCategorySlug,
                excludeProductId: prod.id,
                limit: 8,
                cancelToken: token,
              );
      if (token.isCancelled) return;
      state = state.copyWith(
        relatedProducts: related,
        isLoadingRelated: false,
        clearRelatedError: true,
      );
    } catch (e) {
      if (token.isCancelled) return;
      state = state.copyWith(
        isLoadingRelated: false,
        relatedError: e.toString(),
      );
    }
  }

  Future<void> refresh() => load(forceRefresh: true);

  void selectAttribute(String attrName, String value) {
    final prod = state.product;
    if (prod == null) return;

    var nextAttrs = Map<String, String>.from(state.selectedAttributes)
      ..[attrName] = value;

    ProductVariantItem? matched;
    if (prod.variants.isNotEmpty) {
      final exact = prod.findExactVariantForAttributes(nextAttrs);
      if (exact != null && exact.isCombinable) {
        matched = exact;
      } else {
        // Look for any combinable variant matching this newly selected attribute,
        // preferring one that preserves as many other selected attributes as possible.
        final combinableWithAttr = prod.variants.where(
          (v) =>
              v.isCombinable &&
              v.attributes[attrName]?.toLowerCase() == value.toLowerCase(),
        );
        if (combinableWithAttr.isNotEmpty) {
          ProductVariantItem? best;
          var bestScore = -1;
          var bestInStock = false;
          for (final v in combinableWithAttr) {
            var score = 0;
            for (final entry in nextAttrs.entries) {
              if (v.attributes[entry.key]?.toLowerCase() ==
                  entry.value.toLowerCase()) {
                score++;
              }
            }
            if (score > bestScore ||
                (score == bestScore && v.hasStock && !bestInStock)) {
              bestScore = score;
              best = v;
              bestInStock = v.hasStock;
            }
          }
          matched = best;
          if (matched != null && matched.attributes.isNotEmpty) {
            nextAttrs = {
              ...nextAttrs,
              ...matched.attributes,
            };
          }
        } else {
          matched = exact;
        }
      }
    }

    ref
        .read(productSelectionMemoryProvider.notifier)
        .saveFor([idOrSlug, prod.id, prod.slug], nextAttrs);

    var nextImgIndex = state.activeImageIndex;
    if (matched != null && matched.imageUrl.isNotEmpty) {
      final idx = prod.imageUrls.indexOf(matched.imageUrl);
      if (idx >= 0) nextImgIndex = idx;
    }

    state = state.copyWith(
      selectedAttributes: nextAttrs,
      selectedVariant: matched,
      clearSelectedVariant: matched == null,
      activeImageIndex: nextImgIndex,
    );
  }

  void selectVariantDirect(ProductVariantItem variant) {
    final prod = state.product;
    if (prod == null || !variant.isCombinable) return;

    final nextAttrs = variant.attributes.isNotEmpty
        ? variant.attributes
        : state.selectedAttributes;
    ref
        .read(productSelectionMemoryProvider.notifier)
        .saveFor([idOrSlug, prod.id, prod.slug], nextAttrs);

    var nextImgIndex = state.activeImageIndex;
    if (variant.imageUrl.isNotEmpty) {
      final idx = prod.imageUrls.indexOf(variant.imageUrl);
      if (idx >= 0) nextImgIndex = idx;
    }

    state = state.copyWith(
      selectedAttributes: nextAttrs,
      selectedVariant: variant,
      activeImageIndex: nextImgIndex,
    );
  }

  void setImageIndex(int index) {
    final total = state.galleryImages.length;
    if (total == 0) return;
    final clamped = index.clamp(0, total - 1);
    if (clamped == state.activeImageIndex) return;
    state = state.copyWith(activeImageIndex: clamped);
  }
}

final productDetailsProvider = NotifierProvider.autoDispose
    .family<ProductDetailsController, ProductDetailsViewState, String>(
  ProductDetailsController.new,
);

final productVariantProvider =
    Provider.autoDispose.family<ProductVariantItem?, String>(
  (ref, idOrSlug) =>
      ref.watch(productDetailsProvider(idOrSlug)).selectedVariant,
);

final productImageGalleryProvider = Provider.autoDispose
    .family<({List<String> images, int activeIndex}), String>(
  (ref, idOrSlug) {
    final s = ref.watch(productDetailsProvider(idOrSlug));
    return (images: s.galleryImages, activeIndex: s.activeImageIndex);
  },
);

final relatedProductsProvider =
    Provider.autoDispose.family<List<CatalogProductItem>, String>(
  (ref, idOrSlug) =>
      ref.watch(productDetailsProvider(idOrSlug)).relatedProducts,
);
