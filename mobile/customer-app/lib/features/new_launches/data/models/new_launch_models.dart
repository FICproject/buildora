import '../../../filters/domain/entities/filter_entities.dart';
import '../../../home/data/models/home_models.dart';
import '../../../home/domain/entities/home_entities.dart';
import '../../domain/entities/new_launch_entities.dart';

class NewLaunchShortcutModel extends NewLaunchShortcut {
  const NewLaunchShortcutModel({
    required super.label,
    required super.slug,
    super.categoryId,
    super.childCategoryId,
    super.productTypeId,
    super.categoryGroupSlug,
    super.childCategorySlug,
    super.childCategoryName,
    super.targetType,
    super.productCount,
  });

  static NewLaunchShortcutModel? tryFromJson(Map<String, dynamic> json) {
    final label = (json['displayLabel'] ??
            json['label'] ??
            json['childCategoryName'] ??
            json['name'] ??
            json['categoryName'] ??
            '')
        .toString()
        .trim();
    final slug = (json['slug'] ??
            json['childCategorySlug'] ??
            json['productTypeSlug'] ??
            json['id'] ??
            '')
        .toString()
        .trim();
    if (label.isEmpty || slug.isEmpty) return null;
    final groupSlug = (json['categoryGroupSlug'] ??
            json['mainCategorySlug'] ??
            json['parentSlug'] ??
            '')
        .toString()
        .trim();
    final childSlug = (json['childCategorySlug'] ?? '').toString().trim();
    final childName = (json['childCategoryName'] ?? '').toString().trim();
    return NewLaunchShortcutModel(
      label: label,
      slug: slug,
      categoryId: json['categoryId']?.toString(),
      childCategoryId: json['childCategoryId']?.toString(),
      productTypeId: json['productTypeId']?.toString(),
      categoryGroupSlug: groupSlug.isEmpty ? null : groupSlug,
      childCategorySlug: childSlug.isEmpty ? null : childSlug,
      childCategoryName: childName.isEmpty ? null : childName,
      targetType: (json['targetType'] ?? 'CHILD').toString(),
      productCount: (json['productCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class NewLaunchCollectionModel extends NewLaunchCollection {
  const NewLaunchCollectionModel({
    required super.id,
    required super.title,
    required super.slug,
    super.subtitle,
    super.description,
    super.badgeText,
    super.bannerImageUrl,
    super.displayOrder,
    super.productCount,
    super.shortcuts,
    super.previewProducts,
  });

  static NewLaunchCollectionModel? tryFromJson(
    Map<String, dynamic> json, {
    List<HomeProduct> resolvedProducts = const [],
  }) {
    if (json['isActive'] == false) return null;
    final pubStatus =
        (json['publishStatus'] ?? 'PUBLISHED').toString().toUpperCase();
    if (pubStatus == 'DRAFT' || pubStatus == 'ARCHIVED') return null;

    final id = (json['id'] ?? '').toString().trim();
    final title = (json['title'] ?? json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? id).toString().trim();
    if (id.isEmpty || title.isEmpty || slug.isEmpty) return null;

    final curatedIds = json['productIds'] is List
        ? (json['productIds'] as List).map((e) => e.toString()).toSet()
        : <String>{};

    final mappingsRaw = json['categoryMappings'];
    final shortcuts = mappingsRaw is List
        ? mappingsRaw
            .whereType<Map>()
            .map((e) => NewLaunchShortcutModel.tryFromJson(
                Map<String, dynamic>.from(e)))
            .whereType<NewLaunchShortcut>()
            .toList()
        : const <NewLaunchShortcut>[];

    final matched = curatedIds.isEmpty
        ? resolvedProducts
        : resolvedProducts.where((p) => curatedIds.contains(p.id)).toList();

    return NewLaunchCollectionModel(
      id: id,
      title: title,
      slug: slug,
      subtitle: (json['subtitle'] ?? '').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      badgeText: (json['badgeText'] ?? 'NEW LAUNCH').toString().trim(),
      bannerImageUrl:
          (json['bannerImage'] ?? json['imageUrl'] ?? '').toString().trim(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 9999,
      productCount: (json['productCount'] as num?)?.toInt() ?? matched.length,
      shortcuts: shortcuts,
      previewProducts: matched,
    );
  }
}

class NewLaunchesOverviewDataModel extends NewLaunchesOverviewData {
  const NewLaunchesOverviewDataModel({
    super.collections,
    super.products,
  });

  factory NewLaunchesOverviewDataModel.fromJson(Map<String, dynamic> json) {
    final productsRaw =
        json['products'] is List ? json['products'] as List : const [];
    final products = productsRaw
        .whereType<Map>()
        .map((e) => HomeProductModel.tryFromJson(Map<String, dynamic>.from(e)))
        .whereType<HomeProduct>()
        .toList();

    final collectionsRaw =
        json['collections'] is List ? json['collections'] as List : const [];
    final collections = collectionsRaw
        .whereType<Map>()
        .map((e) => NewLaunchCollectionModel.tryFromJson(
              Map<String, dynamic>.from(e),
              resolvedProducts: products,
            ))
        .whereType<NewLaunchCollection>()
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    return NewLaunchesOverviewDataModel(
      collections: collections,
      products: products,
    );
  }
}

class NewLaunchCollectionDetailDataModel extends NewLaunchCollectionDetailData {
  const NewLaunchCollectionDetailDataModel({
    required super.collection,
    super.collections,
    super.shortcuts,
    super.activeShortcut,
    super.products,
    super.allCollectionProductsCount,
    super.availableBrands,
    super.page,
    super.totalPages,
    super.hasMore,
    super.filterDimensions,
  });

  factory NewLaunchCollectionDetailDataModel.fromJson(
      Map<String, dynamic> json) {
    final productsRaw =
        json['products'] is List ? json['products'] as List : const [];
    final products = productsRaw
        .whereType<Map>()
        .map((e) => HomeProductModel.tryFromJson(Map<String, dynamic>.from(e)))
        .whereType<HomeProduct>()
        .toList();

    final colMap = json['collection'] is Map
        ? Map<String, dynamic>.from(json['collection'] as Map)
        : <String, dynamic>{
            'id': 'collection',
            'title': 'New Launches',
            'slug': 'new-launches',
          };

    final collection = NewLaunchCollectionModel.tryFromJson(
          colMap,
          resolvedProducts: products,
        ) ??
        const NewLaunchCollection(
          id: 'collection',
          title: 'New Launches',
          slug: 'new-launches',
        );

    final collectionsRaw =
        json['collections'] is List ? json['collections'] as List : const [];
    final collections = collectionsRaw
        .whereType<Map>()
        .map((e) => NewLaunchCollectionModel.tryFromJson(
              Map<String, dynamic>.from(e),
              resolvedProducts: products,
            ))
        .whereType<NewLaunchCollection>()
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    final shortcutsRaw =
        json['shortcuts'] is List ? json['shortcuts'] as List : const [];
    final shortcuts = shortcutsRaw
        .whereType<Map>()
        .map((e) =>
            NewLaunchShortcutModel.tryFromJson(Map<String, dynamic>.from(e)))
        .whereType<NewLaunchShortcut>()
        .toList();

    final activeShortcut = json['activeShortcut'] is Map
        ? NewLaunchShortcutModel.tryFromJson(
            Map<String, dynamic>.from(json['activeShortcut'] as Map))
        : null;

    final availFilters = json['availableFilters'] is Map
        ? Map<String, dynamic>.from(json['availableFilters'] as Map)
        : const <String, dynamic>{};
    final rawBrands = availFilters['brands'];
    final brands = rawBrands is List
        ? rawBrands
            .map((e) => (e is Map ? e['name'] ?? e['value'] : e).toString())
            .where((e) => e.trim().isNotEmpty)
            .toList()
        : products
            .map((p) => p.brand)
            .where((b) => b.isNotEmpty)
            .toSet()
            .toList();

    final meta = json['meta'] is Map
        ? Map<String, dynamic>.from(json['meta'] as Map)
        : const <String, dynamic>{};

    final filterDimensions = _parseFilterConfigs(json['filterConfigs']);

    return NewLaunchCollectionDetailDataModel(
      collection: collection,
      collections: collections,
      shortcuts: shortcuts,
      activeShortcut: activeShortcut,
      products: products,
      allCollectionProductsCount:
          (json['allCollectionProductsCount'] as num?)?.toInt() ??
              products.length,
      availableBrands: brands,
      page: (meta['page'] as num?)?.toInt() ?? 1,
      totalPages: (meta['totalPages'] as num?)?.toInt() ?? 1,
      hasMore: meta['hasMore'] as bool? ?? false,
      filterDimensions: filterDimensions,
    );
  }

  static List<DynamicFilterDimension> _parseFilterConfigs(dynamic rawConfigs) {
    if (rawConfigs is! List) return const [];
    final dims = <DynamicFilterDimension>[];
    for (final item in rawConfigs) {
      if (item is! Map) continue;
      final cfg = Map<String, dynamic>.from(item);
      if (cfg['isActive'] == false || cfg['showInCustomer'] == false) continue;
      final id = (cfg['fieldKey'] ?? cfg['key'] ?? cfg['id'] ?? '')
          .toString()
          .trim();
      final name = (cfg['label'] ?? cfg['name'] ?? id).toString().trim();
      if (id.isEmpty || name.isEmpty) continue;
      final rawType =
          (cfg['filterType'] ?? cfg['type'] ?? 'checkbox').toString().toLowerCase();
      final isRange = rawType == 'range' || id.toLowerCase() == 'price';
      final modeRaw =
          (cfg['selectionMode'] ?? '').toString().trim().toUpperCase();
      final rawValues =
          cfg['options'] ?? cfg['values'] ?? cfg['allowedValues'] ?? const [];
      final options = <FilterOptionItem>[];
      if (rawValues is List) {
        for (final v in rawValues) {
          if (v is Map) {
            final vm = Map<String, dynamic>.from(v);
            final val = (vm['value'] ?? vm['label'] ?? '').toString().trim();
            final lbl = (vm['label'] ?? val).toString().trim();
            if (val.isEmpty) continue;
            options.add(
              FilterOptionItem(
                value: val,
                label: lbl,
                count: (vm['count'] as num?)?.toInt(),
              ),
            );
          } else {
            final s = v.toString().trim();
            if (s.isNotEmpty) {
              options.add(FilterOptionItem(value: s, label: s));
            }
          }
        }
      }
      if (!isRange && options.isEmpty) continue;
      dims.add(
        DynamicFilterDimension(
          id: id,
          name: name,
          type: isRange ? FilterDimensionType.range : FilterDimensionType.checkbox,
          selectionMode: modeRaw == 'SINGLE'
              ? FilterSelectionMode.single
              : FilterSelectionMode.multi,
          options: options,
          minPriceBoundary: (cfg['minValue'] as num?)?.toDouble(),
          maxPriceBoundary: (cfg['maxValue'] as num?)?.toDouble(),
          sortOrder: (cfg['sortOrder'] as num?)?.toInt() ?? 9999,
        ),
      );
    }
    dims.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return dims;
  }
}
