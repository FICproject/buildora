/// Hierarchy level within BUILDORA 60's verified 4-tier category taxonomy:
/// Desktop Navigation -> Main Category -> Child Category -> Product Type.
enum CategoryHierarchyLevel {
  main,
  child,
  productType,
}

/// Fourth-tier product type / sub-category under a child category.
class ProductTypeNode {
  final String id;
  final String name;
  final String slug;
  final String childCategoryId;
  final String categorySlug;
  final String description;
  final int sortOrder;
  final int productCount;
  final bool isActive;

  const ProductTypeNode({
    required this.id,
    required this.name,
    required this.slug,
    required this.childCategoryId,
    this.categorySlug = '',
    this.description = '',
    this.sortOrder = 9999,
    this.productCount = 0,
    this.isActive = true,
  });

  bool get hasProducts => productCount > 0;
}

/// Second-level child category (e.g., Cement, TMT Steel Bars, Interior Paints).
class ChildCategoryNode {
  final String id;
  final String name;
  final String slug;
  final String description;
  final String imageUrl;
  final int sortOrder;
  final int productCount;
  final String mainCategoryId;
  final String mainCategorySlug;
  final String mainCategoryName;
  final bool isActive;
  final List<ProductTypeNode> productTypes;

  const ChildCategoryNode({
    required this.id,
    required this.name,
    required this.slug,
    this.description = '',
    this.imageUrl = '',
    this.sortOrder = 9999,
    this.productCount = 0,
    this.mainCategoryId = '',
    this.mainCategorySlug = '',
    this.mainCategoryName = '',
    this.isActive = true,
    this.productTypes = const [],
  });

  bool get hasProducts => productCount > 0;

  ChildCategoryNode copyWith({
    List<ProductTypeNode>? productTypes,
    String? mainCategoryId,
    String? mainCategorySlug,
    String? mainCategoryName,
    int? productCount,
  }) {
    return ChildCategoryNode(
      id: id,
      name: name,
      slug: slug,
      description: description,
      imageUrl: imageUrl,
      sortOrder: sortOrder,
      productCount: productCount ?? this.productCount,
      mainCategoryId: mainCategoryId ?? this.mainCategoryId,
      mainCategorySlug: mainCategorySlug ?? this.mainCategorySlug,
      mainCategoryName: mainCategoryName ?? this.mainCategoryName,
      isActive: isActive,
      productTypes: productTypes ?? this.productTypes,
    );
  }
}

/// Top-level Main Category (e.g., Civil & Interiors, MEP & Lighting).
class MainCategoryNode {
  final String id;
  final String name;
  final String slug;
  final String description;
  final String imageUrl;
  final int sortOrder;
  final int productCount;
  final bool showInNavigation;
  final bool isActive;
  final List<ChildCategoryNode> childCategories;

  const MainCategoryNode({
    required this.id,
    required this.name,
    required this.slug,
    this.description = '',
    this.imageUrl = '',
    this.sortOrder = 9999,
    this.productCount = 0,
    this.showInNavigation = true,
    this.isActive = true,
    this.childCategories = const [],
  });

  bool get hasProducts => productCount > 0;

  MainCategoryNode copyWith({
    List<ChildCategoryNode>? childCategories,
    int? productCount,
  }) {
    return MainCategoryNode(
      id: id,
      name: name,
      slug: slug,
      description: description,
      imageUrl: imageUrl,
      sortOrder: sortOrder,
      productCount: productCount ?? this.productCount,
      showInNavigation: showInNavigation,
      isActive: isActive,
      childCategories: childCategories ?? this.childCategories,
    );
  }
}

/// Complete active taxonomy hierarchy snapshot returned by `/api/v1/taxonomy`.
class TaxonomyHierarchySnapshot {
  final List<MainCategoryNode> mainCategories;
  final List<ChildCategoryNode> childCategories;
  final List<ProductTypeNode> productTypes;
  final DateTime fetchedAt;

  const TaxonomyHierarchySnapshot({
    required this.mainCategories,
    required this.childCategories,
    required this.productTypes,
    required this.fetchedAt,
  });

  bool isStale(Duration maxAge, {DateTime? now}) {
    final current = now ?? DateTime.now();
    return current.difference(fetchedAt) >= maxAge;
  }

  MainCategoryNode? findMainByIdOrSlug(String idOrSlug) {
    final normalized = idOrSlug.trim().toLowerCase();
    for (final main in mainCategories) {
      if (main.id.toLowerCase() == normalized ||
          main.slug.toLowerCase() == normalized) {
        return main;
      }
    }
    return null;
  }

  ChildCategoryNode? findChildByIdOrSlug(String idOrSlug) {
    final normalized = idOrSlug.trim().toLowerCase();
    for (final child in childCategories) {
      if (child.id.toLowerCase() == normalized ||
          child.slug.toLowerCase() == normalized) {
        return child;
      }
    }
    return null;
  }
}

/// Resolved `/api/v1/categories/:slug` landing payload covering both MAIN and CHILD categories.
class CategoryDetailResult {
  final CategoryHierarchyLevel level;
  final MainCategoryNode? mainCategory;
  final ChildCategoryNode? childCategory;
  final List<ChildCategoryNode> childCategories;
  final List<ProductTypeNode> productTypes;
  final DateTime fetchedAt;

  const CategoryDetailResult({
    required this.level,
    this.mainCategory,
    this.childCategory,
    this.childCategories = const [],
    this.productTypes = const [],
    required this.fetchedAt,
  });

  String get id => level == CategoryHierarchyLevel.main
      ? (mainCategory?.id ?? '')
      : (childCategory?.id ?? '');

  String get name => level == CategoryHierarchyLevel.main
      ? (mainCategory?.name ?? '')
      : (childCategory?.name ?? '');

  String get slug => level == CategoryHierarchyLevel.main
      ? (mainCategory?.slug ?? '')
      : (childCategory?.slug ?? '');

  String get description => level == CategoryHierarchyLevel.main
      ? (mainCategory?.description ?? '')
      : (childCategory?.description ?? '');

  String get imageUrl => level == CategoryHierarchyLevel.main
      ? (mainCategory?.imageUrl ?? '')
      : (childCategory?.imageUrl ?? '');

  int get resolvedProductCount => level == CategoryHierarchyLevel.main
      ? (mainCategory?.productCount ?? 0)
      : (childCategory?.productCount ?? 0);

  bool isStale(Duration maxAge, {DateTime? now}) {
    final current = now ?? DateTime.now();
    return current.difference(fetchedAt) >= maxAge;
  }
}

/// Lightweight search hit preserving parent hierarchy context across Main, Child, and Product Type levels.
class CategorySearchHit {
  final CategoryHierarchyLevel level;
  final String id;
  final String name;
  final String slug;
  final String imageUrl;
  final int productCount;
  final String? mainCategoryId;
  final String? mainCategorySlug;
  final String? mainCategoryName;
  final String? childCategoryId;
  final String? childCategorySlug;
  final String? childCategoryName;
  final String? productTypeId;
  final String? productTypeSlug;

  const CategorySearchHit({
    required this.level,
    required this.id,
    required this.name,
    required this.slug,
    this.imageUrl = '',
    this.productCount = 0,
    this.mainCategoryId,
    this.mainCategorySlug,
    this.mainCategoryName,
    this.childCategoryId,
    this.childCategorySlug,
    this.childCategoryName,
    this.productTypeId,
    this.productTypeSlug,
  });

  String get breadcrumbText {
    switch (level) {
      case CategoryHierarchyLevel.main:
        return 'Main Category';
      case CategoryHierarchyLevel.child:
        return (mainCategoryName != null && mainCategoryName!.isNotEmpty)
            ? mainCategoryName!
            : 'Category';
      case CategoryHierarchyLevel.productType:
        final parts = <String>[
          if (mainCategoryName != null && mainCategoryName!.isNotEmpty)
            mainCategoryName!,
          if (childCategoryName != null && childCategoryName!.isNotEmpty)
            childCategoryName!,
        ];
        return parts.isEmpty ? 'Product Type' : parts.join(' • ');
    }
  }
}

/// Typed navigation payload passed to `/products` so downstream PLPs receive exact backend IDs & hierarchy context.
class CategoryListingContext {
  final CategoryHierarchyLevel level;
  final String categoryId;
  final String categorySlug;
  final String categoryName;
  final String? mainCategoryId;
  final String? mainCategorySlug;
  final String? mainCategoryName;
  final String? parentCategoryId;
  final String? parentCategorySlug;
  final String? parentCategoryName;
  final String? productTypeId;
  final String? productTypeSlug;
  final String? productTypeName;
  final int productCount;

  const CategoryListingContext({
    required this.level,
    required this.categoryId,
    required this.categorySlug,
    required this.categoryName,
    this.mainCategoryId,
    this.mainCategorySlug,
    this.mainCategoryName,
    this.parentCategoryId,
    this.parentCategorySlug,
    this.parentCategoryName,
    this.productTypeId,
    this.productTypeSlug,
    this.productTypeName,
    this.productCount = 0,
  });

  Map<String, String> toQueryParameters() {
    final params = <String, String>{
      'level': level.name,
      if (categoryId.isNotEmpty) 'categoryId': categoryId,
      if (categorySlug.isNotEmpty) 'category': categorySlug,
      if (categoryName.isNotEmpty) 'name': categoryName,
      if (mainCategoryId != null && mainCategoryId!.isNotEmpty)
        'mainCategoryId': mainCategoryId!,
      if (mainCategorySlug != null && mainCategorySlug!.isNotEmpty)
        'mainCategory': mainCategorySlug!,
      if (parentCategoryId != null && parentCategoryId!.isNotEmpty)
        'parentCategoryId': parentCategoryId!,
      if (productTypeId != null && productTypeId!.isNotEmpty)
        'productTypeId': productTypeId!,
      if (productTypeSlug != null && productTypeSlug!.isNotEmpty)
        'productType': productTypeSlug!,
    };
    return params;
  }

  String buildRouteLocation() {
    return Uri(
      path: '/products',
      queryParameters: toQueryParameters(),
    ).toString();
  }

  static CategoryListingContext? resolveFromRoute({
    required Uri uri,
    Object? extra,
  }) {
    if (extra is CategoryListingContext) {
      return extra;
    }

    final qp = uri.queryParameters;
    final categorySlug = qp['category'] ?? '';
    final categoryId = qp['categoryId'] ?? '';
    final mainCategorySlug = qp['mainCategory'] ?? '';
    final mainCategoryId = qp['mainCategoryId'] ?? '';
    final productTypeSlug = qp['productType'] ?? '';
    final productTypeId = qp['productTypeId'] ?? '';

    if (categorySlug.isEmpty &&
        categoryId.isEmpty &&
        mainCategorySlug.isEmpty &&
        mainCategoryId.isEmpty &&
        productTypeSlug.isEmpty) {
      return null;
    }

    final rawLevel = (qp['level'] ?? '').toLowerCase();
    final level = switch (rawLevel) {
      'main' => CategoryHierarchyLevel.main,
      'producttype' => CategoryHierarchyLevel.productType,
      _ => productTypeSlug.isNotEmpty || productTypeId.isNotEmpty
          ? CategoryHierarchyLevel.productType
          : (categorySlug.isEmpty && mainCategorySlug.isNotEmpty
              ? CategoryHierarchyLevel.main
              : CategoryHierarchyLevel.child),
    };

    return CategoryListingContext(
      level: level,
      categoryId: categoryId.isNotEmpty ? categoryId : mainCategoryId,
      categorySlug:
          categorySlug.isNotEmpty ? categorySlug : mainCategorySlug,
      categoryName: qp['name'] ??
          (productTypeSlug.isNotEmpty
              ? productTypeSlug
              : (categorySlug.isNotEmpty ? categorySlug : mainCategorySlug)),
      mainCategoryId: mainCategoryId.isEmpty ? null : mainCategoryId,
      mainCategorySlug: mainCategorySlug.isEmpty ? null : mainCategorySlug,
      parentCategoryId: qp['parentCategoryId'],
      productTypeId: productTypeId.isEmpty ? null : productTypeId,
      productTypeSlug: productTypeSlug.isEmpty ? null : productTypeSlug,
    );
  }
}
