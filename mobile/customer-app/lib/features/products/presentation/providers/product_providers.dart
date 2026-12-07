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

  ProductAvailabilityStatus get availabilityStatus {
    final prod = product;
    if (prod == null) return ProductAvailabilityStatus.unavailable;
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
      final prod = await ref.read(productRepositoryProvider).loadProductDetail(
            idOrSlug,
            forceRefresh: forceRefresh,
            cancelToken: detailToken,
          );
      if (detailToken.isCancelled) return;

      final initAttrs = <String, String>{};
      if (prod.attributes.isNotEmpty) {
        for (final attr in prod.attributes) {
          if (attr.options.isNotEmpty) {
            initAttrs[attr.name] = attr.options.first.value;
          }
        }
      } else if (prod.variants.isNotEmpty) {
        initAttrs.addAll(prod.variants.first.attributes);
      }

      final initialVariant = initAttrs.isNotEmpty
          ? (prod.findBestVariantForAttributes(initAttrs) ??
              (prod.variants.isNotEmpty ? prod.variants.first : null))
          : (prod.variants.isNotEmpty ? prod.variants.first : null);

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

    final nextAttrs = Map<String, String>.from(state.selectedAttributes)
      ..[attrName] = value;

    final matched = prod.findExactVariantForAttributes(nextAttrs) ??
        prod.findBestVariantForAttributes(nextAttrs);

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

    var nextImgIndex = state.activeImageIndex;
    if (variant.imageUrl.isNotEmpty) {
      final idx = prod.imageUrls.indexOf(variant.imageUrl);
      if (idx >= 0) nextImgIndex = idx;
    }

    state = state.copyWith(
      selectedAttributes: variant.attributes.isNotEmpty
          ? variant.attributes
          : state.selectedAttributes,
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
