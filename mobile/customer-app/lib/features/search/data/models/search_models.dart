import '../../../products/data/models/product_parsing_helpers.dart';
import '../../domain/entities/search_entities.dart';

double _toDouble(dynamic value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}

int _toInt(dynamic value, {int fallback = 0}) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

String _extractProductImageUrl(Map<String, dynamic> json) {
  final primary = (json['image'] ?? json['imageUrl'] ?? '').toString().trim();
  if (primary.isNotEmpty) return primary;
  final images = json['images'];
  if (images is List && images.isNotEmpty) {
    final first = images.first;
    if (first is String) return first.trim();
    if (first is Map) {
      return (first['url'] ?? first['imageUrl'] ?? '').toString().trim();
    }
  }
  final imageItems = json['imageItems'];
  if (imageItems is List && imageItems.isNotEmpty) {
    final first = imageItems.first;
    if (first is Map) {
      return (first['url'] ?? first['imageUrl'] ?? '').toString().trim();
    }
  }
  return '';
}

class CatalogProductModel {
  CatalogProductModel._();

  static CatalogProductItem? tryFromJson(Map<String, dynamic> json) {
    if (json['isActive'] == false || json['isSuspended'] == true) return null;
    final approval =
        (json['approvalStatus'] ?? 'APPROVED').toString().toUpperCase();
    if (approval != 'APPROVED') return null;

    final id = (json['id'] ?? json['_id'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? id).toString().trim();
    if (id.isEmpty || name.isEmpty) return null;

    final price = _toDouble(json['price']);
    final mrp = _toDouble(json['mrp']);
    final rawDiscount = _toInt(json['discount']);
    final discount = rawDiscount > 0
        ? rawDiscount
        : (mrp > price && mrp > 0 ? (((mrp - price) / mrp) * 100).round() : 0);

    final rawRating = _toDouble(json['rating'], fallback: 0);
    final rating = rawRating > 0 ? rawRating : null;

    final extractedImages = ProductJsonParsingHelpers.extractImageUrls(json);
    final primaryImage = extractedImages.isNotEmpty
        ? extractedImages.first
        : _extractProductImageUrl(json);

    final totalStock = _toInt(json['stockCount'] ?? json['stock'], fallback: 0);
    final reserved = _toInt(json['reservedStock'], fallback: 0);
    final availableStock = json['availableStock'] != null
        ? _toInt(json['availableStock'], fallback: 0).clamp(0, 999999)
        : (totalStock - reserved).clamp(0, 999999);

    final speeds = ProductJsonParsingHelpers.extractDeliverySpeeds(json);
    final isAsap60 = speeds.contains('ASAP_60');
    final rawVariants =
        json['variants'] is List ? (json['variants'] as List) : const [];
    final allVariantsOos =
        ProductJsonParsingHelpers.areAllVariantsOutOfStock(rawVariants);
    final inStock =
        ((json['inStock'] as bool?) ?? (availableStock > 0)) && !allVariantsOos;
    final hasMultiVariants = rawVariants.length > 1;
    final firstVariantId = rawVariants.length == 1 && rawVariants.first is Map
        ? (rawVariants.first['id'] ?? '').toString().trim()
        : null;
    final rawMoq = _toInt(json['moq'], fallback: 1);
    final rawMaxOrder = _toInt(json['maxOrderQuantity'], fallback: 0);
    final rewardPts =
        _toInt(json['rewardPointsPerUnit'] ?? json['rewardPoints'], fallback: 0)
            .clamp(0, 100000);
    final bulkPricing = ProductJsonParsingHelpers.extractBulkPricing(
      json,
      fallbackUnitPrice: price,
    );
    final specSubtitle = ProductJsonParsingHelpers.extractSpecSubtitle(json);
    final gstRate = _toDouble(json['gstRate'], fallback: 18);

    return CatalogProductItem(
      id: id,
      name: name,
      slug: slug,
      sku: (json['sku'] ?? '').toString().trim(),
      brand: (json['brand'] ?? '').toString().trim(),
      brandSlug: (json['brandSlug'] ?? '').toString().trim(),
      imageUrl: primaryImage,
      imageUrls: extractedImages,
      price: price,
      mrp: mrp,
      discount: discount,
      rating: rating,
      reviewCount: _toInt(json['reviewCount'], fallback: 0),
      unit: (json['unit'] ?? json['packSize'] ?? '').toString().trim(),
      availableStock: availableStock,
      inStock: inStock,
      isAsap60: isAsap60,
      mainCategoryId: (json['mainCategoryId'] ?? '').toString().trim(),
      mainCategorySlug: (json['mainCategorySlug'] ?? '').toString().trim(),
      mainCategoryName: (json['mainCategoryName'] ?? '').toString().trim(),
      childCategoryId: (json['childCategoryId'] ?? json['categoryId'] ?? '')
          .toString()
          .trim(),
      childCategorySlug:
          (json['childCategorySlug'] ?? json['categorySlug'] ?? '')
              .toString()
              .trim(),
      childCategoryName: (json['childCategoryName'] ?? json['category'] ?? '')
          .toString()
          .trim(),
      productTypeId: (json['productTypeId'] ?? json['subcategoryId'] ?? '')
          .toString()
          .trim(),
      productTypeSlug:
          (json['productTypeSlug'] ?? json['subcategorySlug'] ?? '')
              .toString()
              .trim(),
      productTypeName: (json['productTypeName'] ?? json['subcategory'] ?? '')
          .toString()
          .trim(),
      moq: rawMoq < 1 ? 1 : rawMoq,
      maxOrderQuantity: rawMaxOrder > 0 ? rawMaxOrder : null,
      hasMultipleVariants: hasMultiVariants,
      variantCount: rawVariants.length,
      allVariantsOutOfStock: allVariantsOos,
      defaultVariantId: firstVariantId != null && firstVariantId.isNotEmpty
          ? firstVariantId
          : null,
      vendorId: (json['vendorId'] ?? '').toString().trim(),
      vendorName: (json['vendorName'] ?? '').toString().trim(),
      rewardPointsPerUnit: rewardPts,
      bulkPricing: bulkPricing,
      specSubtitle: specSubtitle,
      gstRate: gstRate > 0 ? gstRate : 18,
      deliverySpeedAvailable: speeds,
    );
  }
}

class SearchSuggestionsParser {
  SearchSuggestionsParser._();

  static SearchSuggestionsBundle fromJson(
    String query,
    Map<String, dynamic> data,
  ) {
    final products = <SearchSuggestionProduct>[];
    final seenProdIds = <String>{};
    if (data['products'] is List) {
      for (final raw in data['products'] as List) {
        if (raw is! Map<String, dynamic>) continue;
        final item = CatalogProductModel.tryFromJson(raw);
        if (item == null || !seenProdIds.add(item.id)) continue;
        products.add(
          SearchSuggestionProduct(
            id: item.id,
            name: item.name,
            slug: item.slug,
            brand: item.brand,
            price: item.price,
            mrp: item.mrp,
            imageUrl: item.imageUrl,
            categoryName: item.childCategoryName,
            unit: item.unit,
            availableStock: item.availableStock,
            inStock: item.inStock,
            isAsap60: item.isAsap60,
            rating: item.rating,
          ),
        );
      }
    }

    final categories = <SearchSuggestionCategory>[];
    final seenCatKeys = <String>{};
    if (data['categories'] is List) {
      for (final raw in data['categories'] as List) {
        if (raw is! Map<String, dynamic>) continue;
        if (raw['isActive'] == false) continue;
        final id = (raw['id'] ?? '').toString().trim();
        final name = (raw['name'] ?? '').toString().trim();
        final slug = (raw['slug'] ?? '').toString().trim();
        if (id.isEmpty ||
            name.isEmpty ||
            slug.isEmpty ||
            !seenCatKeys.add(slug.toLowerCase())) {
          continue;
        }
        categories.add(
          SearchSuggestionCategory(
            id: id,
            name: name,
            slug: slug,
            imageUrl: (raw['image'] ?? raw['imageUrl'] ?? '').toString().trim(),
            mainCategoryId: (raw['mainCategoryId'] ?? '').toString().trim(),
          ),
        );
      }
    }

    final productTypes = <SearchSuggestionProductType>[];
    final seenTypeIds = <String>{};
    if (data['productTypes'] is List) {
      for (final raw in data['productTypes'] as List) {
        if (raw is! Map<String, dynamic>) continue;
        if (raw['isActive'] == false) continue;
        final id = (raw['id'] ?? '').toString().trim();
        final name = (raw['name'] ?? '').toString().trim();
        final slug = (raw['slug'] ?? '').toString().trim();
        if (id.isEmpty ||
            name.isEmpty ||
            slug.isEmpty ||
            !seenTypeIds.add(id)) {
          continue;
        }
        productTypes.add(
          SearchSuggestionProductType(
            id: id,
            name: name,
            slug: slug,
            categorySlug: (raw['categorySlug'] ?? '').toString().trim(),
            childCategoryName:
                (raw['childCategoryName'] ?? '').toString().trim(),
          ),
        );
      }
    }

    final brands = <SearchSuggestionBrand>[];
    final seenBrandNames = <String>{};
    if (data['brands'] is List) {
      for (final raw in data['brands'] as List) {
        if (raw is! Map<String, dynamic>) continue;
        if (raw['isActive'] == false) continue;
        final id = (raw['id'] ?? '').toString().trim();
        final name = (raw['name'] ?? '').toString().trim();
        final slug = (raw['slug'] ?? name).toString().trim();
        if (name.isEmpty || !seenBrandNames.add(name.toLowerCase())) continue;
        brands.add(
          SearchSuggestionBrand(
            id: id.isNotEmpty ? id : name,
            name: name,
            slug: slug,
            logoUrl: (raw['logo'] ?? raw['logoUrl'] ?? '').toString().trim(),
          ),
        );
      }
    }

    return SearchSuggestionsBundle(
      query: query,
      products: products,
      categories: categories,
      productTypes: productTypes,
      brands: brands,
    );
  }
}

class PaginatedProductsParser {
  PaginatedProductsParser._();

  static PaginatedProductsResult fromEnvelope(
    dynamic rawEnvelope, {
    required int fallbackPage,
    required int fallbackLimit,
  }) {
    List<dynamic> rawItems = const [];
    Map<String, dynamic>? meta;

    if (rawEnvelope is Map<String, dynamic>) {
      if (rawEnvelope['data'] is List) {
        rawItems = rawEnvelope['data'] as List;
      }
      if (rawEnvelope['meta'] is Map<String, dynamic>) {
        meta = rawEnvelope['meta'] as Map<String, dynamic>;
      }
    } else if (rawEnvelope is List) {
      rawItems = rawEnvelope;
    }

    final parsedItems = <CatalogProductItem>[];
    final seenIds = <String>{};
    for (final raw in rawItems) {
      if (raw is! Map<String, dynamic>) continue;
      final item = CatalogProductModel.tryFromJson(raw);
      if (item != null && seenIds.add(item.id)) {
        parsedItems.add(item);
      }
    }

    final total = _toInt(meta?['total'], fallback: parsedItems.length);
    final page = _toInt(meta?['page'], fallback: fallbackPage);
    final limit = _toInt(meta?['limit'], fallback: fallbackLimit);
    final totalPages = _toInt(
      meta?['totalPages'],
      fallback: limit > 0 ? (total / limit).ceil() : 1,
    );

    return PaginatedProductsResult(
      items: parsedItems,
      total: total,
      page: page < 1 ? 1 : page,
      limit: limit < 1 ? fallbackLimit : limit,
      totalPages: totalPages < 1 && parsedItems.isNotEmpty ? 1 : totalPages,
    );
  }
}
