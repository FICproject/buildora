import 'dart:convert';

enum FilterDimensionType { checkbox, range }

enum FilterSelectionMode { multi, single }

/// Backend-supported catalog sorting modes (`products.controller.ts`).
enum CatalogSortOption {
  relevance('relevance', 'Relevance'),
  priceLowToHigh('price_asc', 'Price – Low to High'),
  priceHighToLow('price_desc', 'Price – High to Low'),
  discount('discount', 'Best Discount'),
  latest('latest', 'Newest Launches');

  final String apiValue;
  final String label;

  const CatalogSortOption(this.apiValue, this.label);

  static CatalogSortOption fromApiValue(String? raw) {
    final norm = (raw ?? '').trim().toLowerCase();
    return switch (norm) {
      'price_asc' || 'price-low' => CatalogSortOption.priceLowToHigh,
      'price_desc' || 'price-high' => CatalogSortOption.priceHighToLow,
      'discount' => CatalogSortOption.discount,
      'latest' => CatalogSortOption.latest,
      _ => CatalogSortOption.relevance,
    };
  }
}

/// Option inside a dynamic Admin-configured filter dimension, including optional context-specific count.
class FilterOptionItem {
  final String value;
  final String label;
  final int? count;

  const FilterOptionItem({
    required this.value,
    required this.label,
    this.count,
  });

  String displayText({bool showCount = true}) {
    if (showCount && count != null && count! > 0) {
      return '$label ($count)';
    }
    return label;
  }
}

/// Dynamic category or search filter dimension synced from `/api/v1/filters`.
class DynamicFilterDimension {
  final String id;
  final String name;
  final FilterDimensionType type;
  final FilterSelectionMode selectionMode;
  final List<FilterOptionItem> options;
  final double? minPriceBoundary;
  final double? maxPriceBoundary;
  final int sortOrder;

  const DynamicFilterDimension({
    required this.id,
    required this.name,
    required this.type,
    this.selectionMode = FilterSelectionMode.multi,
    this.options = const [],
    this.minPriceBoundary,
    this.maxPriceBoundary,
    this.sortOrder = 9999,
  });

  bool get isSingleSelect => selectionMode == FilterSelectionMode.single;
}

/// Complete response envelope from `GET /api/v1/filters`.
class FilterConfigurationResult {
  final List<DynamicFilterDimension> dimensions;
  final bool hasFilterConfiguration;
  final int filterConfigVersion;
  final int totalMatchingProducts;
  final DateTime fetchedAt;

  const FilterConfigurationResult({
    required this.dimensions,
    required this.hasFilterConfiguration,
    required this.filterConfigVersion,
    required this.totalMatchingProducts,
    required this.fetchedAt,
  });

  DynamicFilterDimension? get priceDimension {
    for (final dim in dimensions) {
      if (dim.type == FilterDimensionType.range ||
          dim.id.toLowerCase() == 'price') {
        return dim;
      }
    }
    return null;
  }

  List<DynamicFilterDimension> get optionDimensions => dimensions
      .where(
        (d) =>
            d.type != FilterDimensionType.range &&
            d.id.toLowerCase() != 'price' &&
            d.options.isNotEmpty,
      )
      .toList(growable: false);

  bool isStale(Duration maxAge, {DateTime? now}) {
    final current = now ?? DateTime.now();
    return current.difference(fetchedAt) >= maxAge;
  }
}

enum ActiveChipKind {
  childCategory,
  brand,
  subcategory,
  specification,
  price,
  inStock,
  asap60,
}

/// UI chip representation of an applied filter supporting single-tap removal.
class ActiveFilterChipItem {
  final ActiveChipKind kind;
  final String key;
  final String value;
  final String label;

  const ActiveFilterChipItem({
    required this.kind,
    required this.key,
    required this.value,
    required this.label,
  });
}

/// Standardized listing mode sharing the common split-pane catalog interface.
enum CatalogListingMode {
  category,
  newLaunches,
  deals,
}

/// Immutable filter + sort state shared between Search Results, Category Listing, Filter Sheet & Sort Sheet.
class ActiveCatalogFilters {
  final String? mainCategorySlug;
  final String? categorySlug;
  final String? productTypeSlug;
  final String? searchQuery;
  final List<String> selectedChildCategories;
  final List<String> selectedBrands;
  final List<String> selectedSubcategories;
  final Map<String, List<String>> specifications;
  final double? minPrice;
  final double? maxPrice;
  final bool inStockOnly;
  final bool asapOnly;
  final bool newLaunchOnly;
  final bool dealsOnly;
  final String? collectionSlug;
  final CatalogSortOption sortBy;

  const ActiveCatalogFilters({
    this.mainCategorySlug,
    this.categorySlug,
    this.productTypeSlug,
    this.searchQuery,
    this.selectedChildCategories = const [],
    this.selectedBrands = const [],
    this.selectedSubcategories = const [],
    this.specifications = const {},
    this.minPrice,
    this.maxPrice,
    this.inStockOnly = false,
    this.asapOnly = false,
    this.newLaunchOnly = false,
    this.dealsOnly = false,
    this.collectionSlug,
    this.sortBy = CatalogSortOption.relevance,
  });

  int get activeFilterCount {
    var count = selectedChildCategories.length +
        selectedBrands.length +
        selectedSubcategories.length;
    if (minPrice != null || maxPrice != null) count++;
    if (inStockOnly) count++;
    if (asapOnly) count++;
    for (final list in specifications.values) {
      count += list.length;
    }
    return count;
  }

  bool get hasAnyFilter => activeFilterCount > 0;

  ActiveCatalogFilters copyWith({
    String? mainCategorySlug,
    String? categorySlug,
    String? productTypeSlug,
    String? searchQuery,
    List<String>? selectedChildCategories,
    List<String>? selectedBrands,
    List<String>? selectedSubcategories,
    Map<String, List<String>>? specifications,
    double? minPrice,
    double? maxPrice,
    bool clearMinPrice = false,
    bool clearMaxPrice = false,
    bool? inStockOnly,
    bool? asapOnly,
    bool? newLaunchOnly,
    bool? dealsOnly,
    String? collectionSlug,
    CatalogSortOption? sortBy,
  }) {
    return ActiveCatalogFilters(
      mainCategorySlug: mainCategorySlug ?? this.mainCategorySlug,
      categorySlug: categorySlug ?? this.categorySlug,
      productTypeSlug: productTypeSlug ?? this.productTypeSlug,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedChildCategories:
          selectedChildCategories ?? this.selectedChildCategories,
      selectedBrands: selectedBrands ?? this.selectedBrands,
      selectedSubcategories:
          selectedSubcategories ?? this.selectedSubcategories,
      specifications: specifications ?? this.specifications,
      minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      inStockOnly: inStockOnly ?? this.inStockOnly,
      asapOnly: asapOnly ?? this.asapOnly,
      newLaunchOnly: newLaunchOnly ?? this.newLaunchOnly,
      dealsOnly: dealsOnly ?? this.dealsOnly,
      collectionSlug: collectionSlug ?? this.collectionSlug,
      sortBy: sortBy ?? this.sortBy,
    );
  }

  /// Clears user-applied filters while preserving current category/search/listing-mode scope & active sorting.
  ActiveCatalogFilters clearAllFilters() {
    return ActiveCatalogFilters(
      mainCategorySlug: mainCategorySlug,
      categorySlug: categorySlug,
      productTypeSlug: productTypeSlug,
      searchQuery: searchQuery,
      newLaunchOnly: newLaunchOnly,
      dealsOnly: dealsOnly,
      collectionSlug: collectionSlug,
      sortBy: sortBy,
    );
  }

  /// Validates custom price boundaries consistently before applying or calling backend.
  static String? validatePriceRange(
    double? min,
    double? max, {
    double? boundaryMin,
    double? boundaryMax,
  }) {
    if (min != null && min < 0) {
      return 'Minimum price cannot be negative.';
    }
    if (max != null && max < 0) {
      return 'Maximum price cannot be negative.';
    }
    if (min != null && max != null && min > max) {
      return 'Minimum price cannot exceed maximum price.';
    }
    if (boundaryMax != null && min != null && min > boundaryMax) {
      return 'Minimum price exceeds maximum available price (₹${boundaryMax.round()}).';
    }
    if (boundaryMin != null && max != null && max < boundaryMin) {
      return 'Maximum price is below lowest available price (₹${boundaryMin.round()}).';
    }
    return null;
  }

  List<ActiveFilterChipItem> toFilterChips(
    List<DynamicFilterDimension> dimensions,
  ) {
    final dimLabels = <String, String>{
      for (final d in dimensions) d.id.toLowerCase(): d.name,
    };
    final chips = <ActiveFilterChipItem>[];

    for (final child in selectedChildCategories) {
      final prefix = dimLabels['childcategory'] ?? 'Category';
      chips.add(
        ActiveFilterChipItem(
          kind: ActiveChipKind.childCategory,
          key: 'childCategory',
          value: child,
          label: '$prefix: $child',
        ),
      );
    }

    for (final brand in selectedBrands) {
      chips.add(
        ActiveFilterChipItem(
          kind: ActiveChipKind.brand,
          key: 'brand',
          value: brand,
          label: 'Brand: $brand',
        ),
      );
    }

    for (final sub in selectedSubcategories) {
      final prefix = dimLabels['subcategory'] ?? 'Type';
      chips.add(
        ActiveFilterChipItem(
          kind: ActiveChipKind.subcategory,
          key: 'subcategory',
          value: sub,
          label: '$prefix: $sub',
        ),
      );
    }

    if (minPrice != null || maxPrice != null) {
      final minTxt = minPrice != null ? '₹${minPrice!.round()}' : '₹0';
      final maxTxt = maxPrice != null ? '₹${maxPrice!.round()}' : 'Above';
      chips.add(
        ActiveFilterChipItem(
          kind: ActiveChipKind.price,
          key: 'price',
          value: '$minTxt-$maxTxt',
          label: 'Price: $minTxt – $maxTxt',
        ),
      );
    }

    if (inStockOnly) {
      chips.add(
        const ActiveFilterChipItem(
          kind: ActiveChipKind.inStock,
          key: 'inStockOnly',
          value: 'true',
          label: 'In Stock Only',
        ),
      );
    }

    if (asapOnly) {
      chips.add(
        const ActiveFilterChipItem(
          kind: ActiveChipKind.asap60,
          key: 'asapOnly',
          value: 'true',
          label: '60-Min Delivery',
        ),
      );
    }

    for (final entry in specifications.entries) {
      final dimLabel = dimLabels[entry.key.toLowerCase()] ?? entry.key;
      for (final val in entry.value) {
        chips.add(
          ActiveFilterChipItem(
            kind: ActiveChipKind.specification,
            key: entry.key,
            value: val,
            label: '$dimLabel: $val',
          ),
        );
      }
    }

    return chips;
  }

  /// Stable string signature for filter cache keys and request deduplication.
  String toFilterSignature() {
    final sortedSpecs = Map.fromEntries(
      specifications.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
    return jsonEncode({
      'm': mainCategorySlug ?? '',
      'c': categorySlug ?? '',
      'pt': productTypeSlug ?? '',
      'q': (searchQuery ?? '').trim().toLowerCase(),
      'cc': [...selectedChildCategories]..sort(),
      'b': [...selectedBrands]..sort(),
      's': [...selectedSubcategories]..sort(),
      'sp': sortedSpecs,
      'min': minPrice,
      'max': maxPrice,
      'st': inStockOnly,
      'asap': asapOnly,
      'nl': newLaunchOnly,
      'dl': dealsOnly,
      'col': collectionSlug ?? '',
      'sort': sortBy.apiValue,
    });
  }

  /// Converts filters + pagination into exact query params consumed by NestJS `/products` & `/filters`.
  Map<String, dynamic> toBackendQueryParameters({
    int? page,
    int? limit,
    bool includeSortAndPagination = true,
  }) {
    final params = <String, dynamic>{};

    if (mainCategorySlug != null && mainCategorySlug!.trim().isNotEmpty) {
      params['mainCategory'] = mainCategorySlug!.trim();
    }
    if (categorySlug != null && categorySlug!.trim().isNotEmpty) {
      params['category'] = categorySlug!.trim();
    }
    if (selectedChildCategories.isNotEmpty) {
      params['childCategory'] = selectedChildCategories.join(',');
    }

    // Subcategories from explicit productType route OR selected Category/Type filter
    final mergedSubs = <String>{
      if (productTypeSlug != null && productTypeSlug!.trim().isNotEmpty)
        productTypeSlug!.trim(),
      ...selectedSubcategories,
    };
    if (mergedSubs.isNotEmpty) {
      params['subcategory'] = mergedSubs.join(',');
    }

    if (selectedBrands.isNotEmpty) {
      params['brand'] = selectedBrands.join(',');
    }
    if (inStockOnly) {
      params['inStockOnly'] = 'true';
    }
    if (asapOnly) {
      params['asapOnly'] = 'true';
    }
    if (newLaunchOnly) {
      params['newLaunch'] = 'true';
    }
    if (dealsOnly) {
      params['deals'] = 'true';
    }
    if (collectionSlug != null && collectionSlug!.trim().isNotEmpty) {
      params['collection'] = collectionSlug!.trim();
    }
    if (minPrice != null) {
      params['minPrice'] = minPrice!.round().toString();
    }
    if (maxPrice != null) {
      params['maxPrice'] = maxPrice!.round().toString();
    }
    if (specifications.isNotEmpty) {
      final cleanSpecs = <String, List<String>>{};
      for (final entry in specifications.entries) {
        if (entry.value.isNotEmpty) {
          cleanSpecs[entry.key] = entry.value;
        }
      }
      if (cleanSpecs.isNotEmpty) {
        params['specifications'] = jsonEncode(cleanSpecs);
      }
    }
    if (searchQuery != null && searchQuery!.trim().isNotEmpty) {
      params['search'] = searchQuery!.trim();
    }
    if (includeSortAndPagination) {
      params['sortBy'] = sortBy.apiValue;
      if (page != null) params['page'] = page;
      if (limit != null) params['limit'] = limit;
    }

    return params;
  }
}
