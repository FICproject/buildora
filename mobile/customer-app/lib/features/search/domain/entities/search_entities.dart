import '../../../products/domain/entities/product_entities.dart';

/// Product suggestion returned by `/api/v1/search?q=...`.
class SearchSuggestionProduct {
  final String id;
  final String name;
  final String slug;
  final String brand;
  final double price;
  final double mrp;
  final String imageUrl;
  final String categoryName;
  final String unit;
  final int availableStock;
  final bool inStock;
  final bool isAsap60;
  final double? rating;

  const SearchSuggestionProduct({
    required this.id,
    required this.name,
    required this.slug,
    this.brand = '',
    required this.price,
    this.mrp = 0,
    this.imageUrl = '',
    this.categoryName = '',
    this.unit = '',
    this.availableStock = 0,
    this.inStock = true,
    this.isAsap60 = false,
    this.rating,
  });
}

/// Child category suggestion returned by `/api/v1/search?q=...`.
class SearchSuggestionCategory {
  final String id;
  final String name;
  final String slug;
  final String imageUrl;
  final String mainCategoryId;

  const SearchSuggestionCategory({
    required this.id,
    required this.name,
    required this.slug,
    this.imageUrl = '',
    this.mainCategoryId = '',
  });
}

/// Product type suggestion returned by `/api/v1/search?q=...`.
class SearchSuggestionProductType {
  final String id;
  final String name;
  final String slug;
  final String categorySlug;
  final String childCategoryName;

  const SearchSuggestionProductType({
    required this.id,
    required this.name,
    required this.slug,
    this.categorySlug = '',
    this.childCategoryName = '',
  });
}

/// Brand suggestion returned by `/api/v1/search?q=...`.
class SearchSuggestionBrand {
  final String id;
  final String name;
  final String slug;
  final String logoUrl;

  const SearchSuggestionBrand({
    required this.id,
    required this.name,
    required this.slug,
    this.logoUrl = '',
  });
}

/// Complete autocomplete suggestions envelope for a typed search query.
class SearchSuggestionsBundle {
  final String query;
  final List<SearchSuggestionProduct> products;
  final List<SearchSuggestionCategory> categories;
  final List<SearchSuggestionProductType> productTypes;
  final List<SearchSuggestionBrand> brands;

  const SearchSuggestionsBundle({
    required this.query,
    this.products = const [],
    this.categories = const [],
    this.productTypes = const [],
    this.brands = const [],
  });

  bool get isEmpty =>
      products.isEmpty &&
      categories.isEmpty &&
      productTypes.isEmpty &&
      brands.isEmpty;
}

/// Customer-visible product item displayed in paginated search & filtered listing results.
class CatalogProductItem {
  final String id;
  final String name;
  final String slug;
  final String sku;
  final String brand;
  final String brandSlug;
  final String imageUrl;
  final List<String> imageUrls;
  final double price;
  final double mrp;
  final int discount;
  final double? rating;
  final int reviewCount;
  final String unit;
  final int availableStock;
  final bool inStock;
  final bool isAsap60;
  final String mainCategoryId;
  final String mainCategorySlug;
  final String mainCategoryName;
  final String childCategoryId;
  final String childCategorySlug;
  final String childCategoryName;
  final String productTypeId;
  final String productTypeSlug;
  final String productTypeName;
  final int moq;
  final int? maxOrderQuantity;
  final bool hasMultipleVariants;
  final int variantCount;
  final bool allVariantsOutOfStock;
  final String? defaultVariantId;
  final String vendorId;
  final String vendorName;
  final int rewardPointsPerUnit;
  final List<BulkPricingTier> bulkPricing;
  final String specSubtitle;
  final double gstRate;
  final List<String> deliverySpeedAvailable;

  const CatalogProductItem({
    required this.id,
    required this.name,
    required this.slug,
    this.sku = '',
    this.brand = '',
    this.brandSlug = '',
    this.imageUrl = '',
    this.imageUrls = const [],
    required this.price,
    this.mrp = 0,
    this.discount = 0,
    this.rating,
    this.reviewCount = 0,
    this.unit = '',
    this.availableStock = 0,
    this.inStock = true,
    this.isAsap60 = false,
    this.mainCategoryId = '',
    this.mainCategorySlug = '',
    this.mainCategoryName = '',
    this.childCategoryId = '',
    this.childCategorySlug = '',
    this.childCategoryName = '',
    this.productTypeId = '',
    this.productTypeSlug = '',
    this.productTypeName = '',
    this.moq = 1,
    this.maxOrderQuantity,
    this.hasMultipleVariants = false,
    this.variantCount = 0,
    this.allVariantsOutOfStock = false,
    this.defaultVariantId,
    this.vendorId = '',
    this.vendorName = '',
    this.rewardPointsPerUnit = 0,
    this.bulkPricing = const [],
    this.specSubtitle = '',
    this.gstRate = 18,
    this.deliverySpeedAvailable = const [],
  });

  bool get isEffectivelyOutOfStock =>
      !inStock || availableStock <= 0 || allVariantsOutOfStock;
}

/// Paginated response wrapper matching NestJS `/api/v1/products` (`{ data, meta }`).
class PaginatedProductsResult {
  final List<CatalogProductItem> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const PaginatedProductsResult({
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
  });

  bool get hasMore => page < totalPages && items.isNotEmpty;
}
