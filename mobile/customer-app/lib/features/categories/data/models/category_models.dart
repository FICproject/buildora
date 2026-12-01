import '../../domain/entities/category_entities.dart';

int _parseInt(dynamic value, {int fallback = 0}) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

int _parseSortOrder(dynamic value) => _parseInt(value, fallback: 9999);

int _parseCount(Map<String, dynamic> json) {
  final raw = _parseInt(json['productCount'] ?? json['itemCount'], fallback: 0);
  return raw < 0 ? 0 : raw;
}

String _readImageUrl(Map<String, dynamic> json) {
  return (json['image'] ?? json['imageUrl'] ?? '').toString().trim();
}

int _compareBySortOrderThenName(
  int sortA,
  String nameA,
  int sortB,
  String nameB,
) {
  final orderDiff = sortA.compareTo(sortB);
  if (orderDiff != 0) return orderDiff;
  return nameA.toLowerCase().compareTo(nameB.toLowerCase());
}

class ProductTypeModel extends ProductTypeNode {
  const ProductTypeModel({
    required super.id,
    required super.name,
    required super.slug,
    required super.childCategoryId,
    super.categorySlug,
    super.description,
    super.sortOrder,
    super.productCount,
    super.isActive,
  });

  static ProductTypeNode? tryFromJson(
    Map<String, dynamic> json, {
    String fallbackChildId = '',
    String fallbackCategorySlug = '',
  }) {
    if (json['isActive'] == false) return null;
    final id = (json['id'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? '').toString().trim();
    if (id.isEmpty || name.isEmpty || slug.isEmpty) return null;

    final childId = (json['childCategoryId'] ??
            json['categoryId'] ??
            json['parentCategoryId'] ??
            fallbackChildId)
        .toString()
        .trim();
    final catSlug =
        (json['categorySlug'] ?? fallbackCategorySlug).toString().trim();

    return ProductTypeModel(
      id: id,
      name: name,
      slug: slug,
      childCategoryId: childId,
      categorySlug: catSlug,
      description: (json['description'] ?? '').toString().trim(),
      sortOrder: _parseSortOrder(json['sortOrder']),
      productCount: _parseCount(json),
      isActive: true,
    );
  }
}

class ChildCategoryModel extends ChildCategoryNode {
  const ChildCategoryModel({
    required super.id,
    required super.name,
    required super.slug,
    super.description,
    super.imageUrl,
    super.sortOrder,
    super.productCount,
    super.mainCategoryId,
    super.mainCategorySlug,
    super.mainCategoryName,
    super.isActive,
    super.productTypes,
  });

  static ChildCategoryNode? tryFromJson(
    Map<String, dynamic> json, {
    String fallbackMainId = '',
    String fallbackMainSlug = '',
    String fallbackMainName = '',
  }) {
    if (json['isActive'] == false) return null;

    // Exclude child category if inline parent main category is marked inactive.
    final embeddedMain = json['mainCategory'];
    if (embeddedMain is Map<String, dynamic> &&
        embeddedMain['isActive'] == false) {
      return null;
    }

    final id = (json['id'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? '').toString().trim();
    if (id.isEmpty || name.isEmpty || slug.isEmpty) return null;

    final mainId = (json['mainCategoryId'] ??
            (embeddedMain is Map ? embeddedMain['id'] : null) ??
            fallbackMainId)
        .toString()
        .trim();
    final mainSlug = (json['mainCategorySlug'] ??
            (embeddedMain is Map ? embeddedMain['slug'] : null) ??
            fallbackMainSlug)
        .toString()
        .trim();
    final mainName = (json['mainCategoryName'] ??
            (embeddedMain is Map ? embeddedMain['name'] : null) ??
            fallbackMainName)
        .toString()
        .trim();

    final parsedTypes = <ProductTypeNode>[];
    final seenTypeIds = <String>{};
    final rawTypes = json['subcategories'] ?? json['productTypes'];
    if (rawTypes is List) {
      for (final item in rawTypes) {
        if (item is Map<String, dynamic>) {
          final node = ProductTypeModel.tryFromJson(
            item,
            fallbackChildId: id,
            fallbackCategorySlug: slug,
          );
          if (node != null && seenTypeIds.add(node.id)) {
            parsedTypes.add(node);
          }
        }
      }
    }
    parsedTypes.sort(
      (a, b) => _compareBySortOrderThenName(
        a.sortOrder,
        a.name,
        b.sortOrder,
        b.name,
      ),
    );

    return ChildCategoryModel(
      id: id,
      name: name,
      slug: slug,
      description: (json['description'] ?? '').toString().trim(),
      imageUrl: _readImageUrl(json),
      sortOrder: _parseSortOrder(json['sortOrder']),
      productCount: _parseCount(json),
      mainCategoryId: mainId,
      mainCategorySlug: mainSlug,
      mainCategoryName: mainName,
      isActive: true,
      productTypes: parsedTypes,
    );
  }
}

class MainCategoryModel extends MainCategoryNode {
  const MainCategoryModel({
    required super.id,
    required super.name,
    required super.slug,
    super.description,
    super.imageUrl,
    super.sortOrder,
    super.productCount,
    super.showInNavigation,
    super.isActive,
    super.childCategories,
  });

  static MainCategoryNode? tryFromJson(
    Map<String, dynamic> json, {
    bool requireShowInNavigation = true,
  }) {
    if (json['isActive'] == false) return null;
    final showInNav = json['showInNavigation'] as bool? ?? true;
    if (requireShowInNavigation && !showInNav) return null;

    final id = (json['id'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? '').toString().trim();
    if (id.isEmpty || name.isEmpty || slug.isEmpty) return null;

    final parsedChildren = <ChildCategoryNode>[];
    final seenChildIds = <String>{};
    final rawChildren = json['childCategories'];
    if (rawChildren is List) {
      for (final item in rawChildren) {
        if (item is Map<String, dynamic>) {
          final child = ChildCategoryModel.tryFromJson(
            item,
            fallbackMainId: id,
            fallbackMainSlug: slug,
            fallbackMainName: name,
          );
          if (child != null && seenChildIds.add(child.id)) {
            parsedChildren.add(child);
          }
        }
      }
    }
    parsedChildren.sort(
      (a, b) => _compareBySortOrderThenName(
        a.sortOrder,
        a.name,
        b.sortOrder,
        b.name,
      ),
    );

    return MainCategoryModel(
      id: id,
      name: name,
      slug: slug,
      description: (json['description'] ?? '').toString().trim(),
      imageUrl: _readImageUrl(json),
      sortOrder: _parseSortOrder(json['sortOrder']),
      productCount: _parseCount(json),
      showInNavigation: showInNav,
      isActive: true,
      childCategories: parsedChildren,
    );
  }
}

/// Normalizes full `/api/v1/taxonomy` payload into a consistent active hierarchy.
class TaxonomyParser {
  TaxonomyParser._();

  static TaxonomyHierarchySnapshot fromJson(
    Map<String, dynamic> json, {
    DateTime? fetchedAt,
  }) {
    final inactiveMainIds = <String>{};
    final inactiveMainSlugs = <String>{};
    final inactiveChildIds = <String>{};

    // Track explicitly inactive main categories so orphaned inactive children never leak.
    void trackInactiveMain(dynamic list) {
      if (list is! List) return;
      for (final item in list) {
        if (item is Map<String, dynamic> && item['isActive'] == false) {
          final id = (item['id'] ?? '').toString().trim().toLowerCase();
          final slug = (item['slug'] ?? '').toString().trim().toLowerCase();
          if (id.isNotEmpty) inactiveMainIds.add(id);
          if (slug.isNotEmpty) inactiveMainSlugs.add(slug);
        }
      }
    }

    trackInactiveMain(json['mainCategories']);
    trackInactiveMain(json['allMainCategories']);

    final mainListRaw = (json['mainCategories'] is List &&
            (json['mainCategories'] as List).isNotEmpty)
        ? json['mainCategories'] as List
        : (json['allMainCategories'] is List
            ? json['allMainCategories'] as List
            : const <dynamic>[]);

    final mainsById = <String, MainCategoryNode>{};
    final seenMainSlugs = <String>{};
    for (final item in mainListRaw) {
      if (item is Map<String, dynamic>) {
        final main = MainCategoryModel.tryFromJson(
          item,
          requireShowInNavigation: json['mainCategories'] is List,
        );
        if (main != null && seenMainSlugs.add(main.slug.toLowerCase())) {
          mainsById[main.id] = main;
        }
      }
    }

    // Track explicitly inactive child categories so nested product types under them are excluded.
    final rawChildren = json['childCategories'];
    if (rawChildren is List) {
      for (final item in rawChildren) {
        if (item is Map<String, dynamic> && item['isActive'] == false) {
          final cid = (item['id'] ?? '').toString().trim().toLowerCase();
          if (cid.isNotEmpty) inactiveChildIds.add(cid);
        }
      }
    }

    // Parse flat active child categories + nested tree children cleanly.
    final childrenById = <String, ChildCategoryNode>{};
    final seenChildSlugs = <String>{};

    void absorbChild(ChildCategoryNode child) {
      final mainIdKey = child.mainCategoryId.trim().toLowerCase();
      final mainSlugKey = child.mainCategorySlug.trim().toLowerCase();
      if (inactiveMainIds.contains(mainIdKey) ||
          inactiveMainSlugs.contains(mainSlugKey)) {
        return;
      }
      if (inactiveChildIds.contains(child.id.toLowerCase())) {
        return;
      }

      // If parent Main Category list is populated and child declares a mainCategoryId,
      // require that parent Main Category to exist in active mains (filters out disabled hierarchy).
      if (mainsById.isNotEmpty &&
          child.mainCategoryId.isNotEmpty &&
          !mainsById.containsKey(child.mainCategoryId)) {
        return;
      }

      final existing = childrenById[child.id];
      if (existing != null) {
        // Merge nested productTypes if the flat list item didn't carry them.
        if (existing.productTypes.isEmpty && child.productTypes.isNotEmpty) {
          childrenById[child.id] =
              existing.copyWith(productTypes: child.productTypes);
        }
        return;
      }

      if (!seenChildSlugs.add(child.slug.toLowerCase())) return;
      final resolvedMain = mainsById[child.mainCategoryId];
      childrenById[child.id] = child.copyWith(
        mainCategorySlug: child.mainCategorySlug.isNotEmpty
            ? child.mainCategorySlug
            : (resolvedMain?.slug ?? ''),
        mainCategoryName: child.mainCategoryName.isNotEmpty
            ? child.mainCategoryName
            : (resolvedMain?.name ?? ''),
      );
    }

    if (rawChildren is List) {
      for (final item in rawChildren) {
        if (item is Map<String, dynamic>) {
          final child = ChildCategoryModel.tryFromJson(item);
          if (child != null) absorbChild(child);
        }
      }
    }

    // Absorb nested children from `tree` or embedded `mainCategories[i].childCategories`
    final rawTree = json['tree'];
    if (rawTree is List) {
      for (final node in rawTree) {
        if (node is Map<String, dynamic>) {
          final main = MainCategoryModel.tryFromJson(node,
              requireShowInNavigation: false);
          if (main != null) {
            mainsById.putIfAbsent(main.id, () => main);
            for (final child in main.childCategories) {
              absorbChild(child);
            }
          }
        }
      }
    }
    for (final main in mainsById.values) {
      for (final child in main.childCategories) {
        absorbChild(child);
      }
    }

    // Parse all active ProductTypes and attach them to their active ChildCategoryNode.
    final typesById = <String, ProductTypeNode>{};
    void absorbProductType(ProductTypeNode pt) {
      if (inactiveChildIds.contains(pt.childCategoryId.toLowerCase())) return;
      ChildCategoryNode? parentChild = childrenById[pt.childCategoryId];
      if (parentChild == null && pt.categorySlug.isNotEmpty) {
        final slugLower = pt.categorySlug.toLowerCase();
        for (final c in childrenById.values) {
          if (c.slug.toLowerCase() == slugLower) {
            parentChild = c;
            break;
          }
        }
      }
      if (parentChild == null) return;
      typesById[pt.id] = pt;
    }

    final rawTypes = json['productTypes'];
    if (rawTypes is List) {
      for (final item in rawTypes) {
        if (item is Map<String, dynamic>) {
          final pt = ProductTypeModel.tryFromJson(item);
          if (pt != null) absorbProductType(pt);
        }
      }
    }
    for (final child in childrenById.values) {
      for (final pt in child.productTypes) {
        absorbProductType(pt);
      }
    }

    final sortedTypes = typesById.values.toList()
      ..sort((a, b) => _compareBySortOrderThenName(
            a.sortOrder,
            a.name,
            b.sortOrder,
            b.name,
          ));

    // Rebuild each child category with its complete sorted active productTypes list.
    final typesByChildId = <String, List<ProductTypeNode>>{};
    for (final pt in sortedTypes) {
      final resolvedChildId = childrenById.containsKey(pt.childCategoryId)
          ? pt.childCategoryId
          : (childrenById.values
                  .where(
                      (c) => c.slug.toLowerCase() == pt.categorySlug.toLowerCase())
                  .map((c) => c.id)
                  .firstOrNull ??
              '');
      if (resolvedChildId.isNotEmpty) {
        typesByChildId.putIfAbsent(resolvedChildId, () => []).add(pt);
      }
    }

    final sortedChildren = <ChildCategoryNode>[];
    for (final child in childrenById.values) {
      final attachedTypes = typesByChildId[child.id] ?? child.productTypes;
      sortedChildren.add(child.copyWith(productTypes: attachedTypes));
    }
    sortedChildren.sort(
      (a, b) => _compareBySortOrderThenName(
        a.sortOrder,
        a.name,
        b.sortOrder,
        b.name,
      ),
    );

    // Attach active children back onto each MainCategoryNode in backend sort order.
    final childrenByMainId = <String, List<ChildCategoryNode>>{};
    for (final child in sortedChildren) {
      if (child.mainCategoryId.isNotEmpty) {
        childrenByMainId
            .putIfAbsent(child.mainCategoryId, () => [])
            .add(child);
      }
    }

    final sortedMains = <MainCategoryNode>[];
    for (final main in mainsById.values) {
      final attachedChildren =
          childrenByMainId[main.id] ?? main.childCategories;
      sortedMains.add(main.copyWith(childCategories: attachedChildren));
    }
    sortedMains.sort(
      (a, b) => _compareBySortOrderThenName(
        a.sortOrder,
        a.name,
        b.sortOrder,
        b.name,
      ),
    );

    return TaxonomyHierarchySnapshot(
      mainCategories: sortedMains,
      childCategories: sortedChildren,
      productTypes: sortedTypes,
      fetchedAt: fetchedAt ?? DateTime.now(),
    );
  }
}

/// Parses `/api/v1/categories/:slug` response wrapper `{ success, level, data }`.
class CategoryDetailParser {
  CategoryDetailParser._();

  static CategoryDetailResult? tryFromApiEnvelope(
    Map<String, dynamic> rawEnvelope, {
    DateTime? fetchedAt,
  }) {
    final data = rawEnvelope['data'];
    if (data is! Map<String, dynamic>) return null;
    if (data['isActive'] == false) return null;

    final rawLevel = (rawEnvelope['level'] ?? '').toString().toUpperCase();
    final looksLikeMain =
        rawLevel == 'MAIN' || data.containsKey('childCategories');
    final now = fetchedAt ?? DateTime.now();

    if (looksLikeMain) {
      final main = MainCategoryModel.tryFromJson(
        data,
        requireShowInNavigation: false,
      );
      if (main == null) return null;

      return CategoryDetailResult(
        level: CategoryHierarchyLevel.main,
        mainCategory: main,
        childCategories: main.childCategories,
        fetchedAt: now,
      );
    }

    final child = ChildCategoryModel.tryFromJson(data);
    if (child == null) return null;

    final embeddedMain = data['mainCategory'];
    MainCategoryNode? parentMain;
    if (embeddedMain is Map<String, dynamic>) {
      parentMain = MainCategoryModel.tryFromJson(
        embeddedMain,
        requireShowInNavigation: false,
      );
    }

    return CategoryDetailResult(
      level: CategoryHierarchyLevel.child,
      mainCategory: parentMain,
      childCategory: child,
      productTypes: child.productTypes,
      fetchedAt: now,
    );
  }
}
