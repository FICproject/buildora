import '../../../products/data/models/product_parsing_helpers.dart';
import '../../domain/entities/home_entities.dart';

class HomeBannerModel extends HomeBanner {
  const HomeBannerModel({
    required super.id,
    required super.badge,
    required super.title,
    required super.subtitle,
    required super.ctaLabel,
    required super.ctaUrl,
    required super.imageUrl,
    super.desktopImageUrl,
    super.mobileImageUrl,
    super.position,
  });

  static DateTime? _parseBoundaryDate(dynamic raw, {required bool endOfDay}) {
    if (raw == null) return null;
    final clean = raw.toString().trim();
    if (clean.isEmpty) return null;
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(clean)) {
      return DateTime.tryParse(
        '${clean}T${endOfDay ? '23:59:59.999' : '00:00:00.000'}',
      );
    }
    return DateTime.tryParse(clean);
  }

  static HomeBannerModel? tryFromJson(Map<String, dynamic> json) {
    final status = (json['status'] ?? 'PUBLISHED').toString().toUpperCase();
    final isActive = json['isActive'] as bool? ?? true;
    if (!isActive || status != 'PUBLISHED') {
      return null;
    }
    final rawApproval = json['approvalStatus']?.toString().trim().toUpperCase();
    if (rawApproval != null &&
        rawApproval.isNotEmpty &&
        rawApproval != 'APPROVED') {
      return null;
    }

    final now = DateTime.now();
    final startDate = _parseBoundaryDate(json['startDate'], endOfDay: false);
    if (startDate != null && now.isBefore(startDate)) return null;
    final endDate = _parseBoundaryDate(json['endDate'], endOfDay: true);
    if (endDate != null && now.isAfter(endDate)) return null;

    final title = (json['title'] ?? '').toString().trim();
    final ctaUrl = (json['ctaUrl'] ?? '/products').toString().trim();
    if (title.isEmpty || ctaUrl.isEmpty) return null;

    final publishedPayload = json['publishedPayload'];
    final payloadMap =
        publishedPayload is Map<String, dynamic> ? publishedPayload : null;
    final desktopImage = (json['desktopImageUrl'] ??
            payloadMap?['desktopImageUrl'] ??
            json['imageUrl'] ??
            payloadMap?['imageUrl'] ??
            '')
        .toString()
        .trim();
    final mobileImage = (json['mobileImageUrl'] ??
            payloadMap?['mobileImageUrl'] ??
            desktopImage)
        .toString()
        .trim();
    final effectiveMobileImage =
        mobileImage.isNotEmpty ? mobileImage : desktopImage;

    return HomeBannerModel(
      id: (json['id'] ?? title).toString(),
      badge: (json['badge'] ?? 'FEATURED').toString().trim(),
      title: title,
      subtitle: (json['subtitle'] ?? '').toString().trim(),
      ctaLabel: (json['ctaLabel'] ?? 'Explore Now').toString().trim(),
      ctaUrl: ctaUrl,
      imageUrl: effectiveMobileImage,
      desktopImageUrl: desktopImage,
      mobileImageUrl: mobileImage,
      position: (json['position'] as num?)?.toInt() ?? 999,
    );
  }
}

class HomeCategoryModel extends HomeCategory {
  const HomeCategoryModel({
    required super.id,
    required super.name,
    required super.slug,
    super.imageUrl,
    super.productCount,
    super.subcategoryCount,
    super.sortOrder,
    super.mainCategoryId,
    super.mainCategorySlug,
  });

  static HomeCategoryModel? tryFromJson(Map<String, dynamic> json) {
    if (json['isActive'] == false) return null;
    final id = (json['id'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? '').toString().trim();
    if (id.isEmpty || name.isEmpty || slug.isEmpty) return null;

    final subList = json['subcategories'] ??
        json['productTypes'] ??
        json['childCategories'];
    final activeSubCount = subList is List
        ? subList.where((s) => s is Map && s['isActive'] != false).length
        : 0;

    return HomeCategoryModel(
      id: id,
      name: name,
      slug: slug,
      imageUrl: (json['image'] ?? json['imageUrl'] ?? '').toString().trim(),
      productCount:
          ((json['productCount'] ?? json['itemCount']) as num?)?.toInt() ?? 0,
      subcategoryCount: activeSubCount,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 9999,
      mainCategoryId: json['mainCategoryId']?.toString(),
      mainCategorySlug: json['mainCategorySlug']?.toString(),
    );
  }
}

class HomeProductModel extends HomeProduct {
  const HomeProductModel({
    required super.id,
    required super.name,
    required super.slug,
    required super.price,
    required super.mrp,
    required super.unit,
    super.brand,
    super.imageUrl,
    super.imageUrls,
    super.discountPercent,
    super.rating,
    super.reviewCount,
    super.availableStock,
    super.inStock,
    super.isAsap60,
    super.isBestSeller,
    super.isDealOfTheDay,
    super.isNewLaunch,
    super.categoryName,
    super.categorySlug,
    super.moq,
    super.maxOrderQuantity,
    super.hasMultipleVariants,
    super.variantCount,
    super.allVariantsOutOfStock,
    super.defaultVariantId,
    super.vendorId,
    super.vendorName,
    super.rewardPointsPerUnit,
    super.bulkPricing,
    super.specSubtitle,
    super.gstRate,
    super.deliverySpeedAvailable,
    super.dealStartDate,
    super.dealEndDate,
  });

  static DateTime? _parseOptionalDate(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text);
  }

  static HomeProductModel? tryFromJson(Map<String, dynamic> json) {
    if (json['isActive'] == false ||
        json['isSuspended'] == true ||
        json['isDeleted'] == true ||
        json['isPublished'] == false) {
      return null;
    }
    final publishStatus = json['publishStatus']?.toString().toUpperCase();
    if (publishStatus != null &&
        publishStatus.isNotEmpty &&
        publishStatus != 'PUBLISHED') {
      return null;
    }
    final approvalStatus = json['approvalStatus']?.toString().toUpperCase();
    if (approvalStatus != null &&
        approvalStatus.isNotEmpty &&
        approvalStatus != 'APPROVED') {
      return null;
    }

    final id = (json['id'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? id).toString().trim();
    final price = (json['price'] as num?)?.toDouble() ?? 0;
    if (id.isEmpty || name.isEmpty || price <= 0) return null;

    final rawMrp = (json['mrp'] as num?)?.toDouble() ?? price;
    final mrp = rawMrp >= price ? rawMrp : price;

    // Only show discount when backend or MRP > selling price yields valid discount
    final backendDiscount = (json['discount'] as num?)?.toInt() ?? 0;
    final computedDiscount =
        (mrp > price && mrp > 0) ? (((mrp - price) / mrp) * 100).round() : 0;
    final effectiveDiscount =
        backendDiscount > 0 ? backendDiscount : computedDiscount;

    final extractedImages = ProductJsonParsingHelpers.extractImageUrls(json);
    final primaryImage = extractedImages.isNotEmpty ? extractedImages.first : '';

    final speeds = ProductJsonParsingHelpers.extractDeliverySpeeds(json);
    final isAsap = speeds.contains('ASAP_60');

    final availStock = (json['availableStock'] ?? json['stockCount']) as num?;
    final stockCount = availStock?.toInt() ?? 0;
    final rawVariants =
        json['variants'] is List ? (json['variants'] as List) : const [];
    final allVariantsOos =
        ProductJsonParsingHelpers.areAllVariantsOutOfStock(rawVariants);
    final inStock =
        ((json['inStock'] as bool?) ?? (stockCount > 0)) && !allVariantsOos;
    final hasMultiVariants = rawVariants.length > 1;
    final firstVariantId = rawVariants.length == 1 && rawVariants.first is Map
        ? (rawVariants.first['id'] ?? '').toString().trim()
        : null;
    final rawMoq = (json['moq'] as num?)?.toInt() ?? 1;
    final rawMaxOrder = (json['maxOrderQuantity'] as num?)?.toInt();
    final bulkPricing = ProductJsonParsingHelpers.extractBulkPricing(
      json,
      fallbackUnitPrice: price,
    );
    final specSubtitle = ProductJsonParsingHelpers.extractSpecSubtitle(json);
    final gstRate = (json['gstRate'] as num?)?.toDouble() ?? 18;

    return HomeProductModel(
      id: id,
      name: name,
      slug: slug,
      brand: (json['brand'] ?? '').toString().trim(),
      imageUrl: primaryImage,
      imageUrls: extractedImages,
      price: price,
      mrp: mrp,
      discountPercent: effectiveDiscount,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      unit: (json['unit'] ?? json['packSize'] ?? 'unit').toString().trim(),
      availableStock: stockCount,
      inStock: inStock,
      isAsap60: isAsap,
      isBestSeller: json['isBestSeller'] as bool? ?? false,
      isDealOfTheDay: json['isDealOfTheDay'] as bool? ?? false,
      isNewLaunch: json['isNewLaunch'] as bool? ?? false,
      categoryName: (json['childCategoryName'] ?? json['category'] ?? '')
          .toString()
          .trim(),
      categorySlug: (json['childCategorySlug'] ?? json['categorySlug'] ?? '')
          .toString()
          .trim(),
      moq: rawMoq < 1 ? 1 : rawMoq,
      maxOrderQuantity:
          rawMaxOrder != null && rawMaxOrder > 0 ? rawMaxOrder : null,
      hasMultipleVariants: hasMultiVariants,
      variantCount: rawVariants.length,
      allVariantsOutOfStock: allVariantsOos,
      defaultVariantId: firstVariantId != null && firstVariantId.isNotEmpty
          ? firstVariantId
          : null,
      vendorId: (json['vendorId'] ?? '').toString().trim(),
      vendorName: (json['vendorName'] ?? '').toString().trim(),
      rewardPointsPerUnit:
          ((json['rewardPointsPerUnit'] ?? json['rewardPoints']) as num?)
                  ?.toInt()
                  .clamp(0, 100000) ??
              0,
      bulkPricing: bulkPricing,
      specSubtitle: specSubtitle,
      gstRate: gstRate,
      deliverySpeedAvailable: speeds,
      dealStartDate: _parseOptionalDate(
        json['dealStartDate'] ?? json['dealStartsAt'] ?? json['startDate'],
      ),
      dealEndDate: _parseOptionalDate(
        json['dealEndDate'] ??
            json['dealEndsAt'] ??
            json['dealExpiresAt'] ??
            json['endDate'],
      ),
    );
  }
}

class HomeNewLaunchCollectionModel extends HomeNewLaunchCollection {
  const HomeNewLaunchCollectionModel({
    required super.id,
    required super.title,
    required super.slug,
    super.imageUrl,
    super.productCount,
    super.displayOrder,
    super.products,
  });

  static HomeNewLaunchCollectionModel? tryFromJson(
    Map<String, dynamic> json, {
    List<HomeProduct> resolvedProducts = const [],
  }) {
    if (json['isActive'] == false) return null;
    final pubStatus =
        (json['publishStatus'] ?? 'PUBLISHED').toString().toUpperCase();
    if (pubStatus == 'DRAFT') return null;

    final id = (json['id'] ?? '').toString().trim();
    final title = (json['title'] ?? json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? id).toString().trim();
    if (id.isEmpty || title.isEmpty || slug.isEmpty) return null;

    final curatedIds = json['productIds'] is List
        ? (json['productIds'] as List).map((e) => e.toString()).toSet()
        : <String>{};

    return HomeNewLaunchCollectionModel(
      id: id,
      title: title,
      slug: slug,
      imageUrl:
          (json['imageUrl'] ?? json['bannerImage'] ?? '').toString().trim(),
      productCount:
          (json['productCount'] as num?)?.toInt() ?? resolvedProducts.length,
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 9999,
      products: resolvedProducts
          .where((p) => curatedIds.isEmpty || curatedIds.contains(p.id))
          .toList(),
    );
  }
}

class HomeCmsBlockModel extends HomeCmsBlock {
  const HomeCmsBlockModel({
    required super.id,
    required super.contentType,
    required super.title,
    super.subtitle,
    super.badge,
    super.ctaLabel,
    super.ctaUrl,
    super.imageUrl,
    super.position,
    super.highlights,
  });

  static String sanitizeCtaUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('/')) return trimmed;
    final parsed = Uri.tryParse(trimmed);
    if (parsed != null &&
        (parsed.scheme == 'http' || parsed.scheme == 'https') &&
        parsed.host.isNotEmpty) {
      return trimmed;
    }
    return '';
  }

  static HomeCmsBlockModel? tryFromJson(
    Map<String, dynamic> json, {
    String? expectedType,
  }) {
    if (json['isActive'] == false) return null;
    final status = (json['status'] ?? 'PUBLISHED').toString().toUpperCase();
    if (status != 'PUBLISHED') return null;

    final now = DateTime.now();
    final startRaw = json['startDate']?.toString();
    if (startRaw != null && startRaw.isNotEmpty) {
      final start = DateTime.tryParse(startRaw);
      if (start != null && now.isBefore(start)) return null;
    }
    final endRaw = json['endDate']?.toString();
    if (endRaw != null && endRaw.isNotEmpty) {
      final end = DateTime.tryParse(endRaw);
      if (end != null && now.isAfter(end)) return null;
    }

    final itemType =
        (json['contentType'] ?? expectedType ?? '').toString().toUpperCase();
    if (expectedType != null &&
        itemType.isNotEmpty &&
        itemType != expectedType.toUpperCase()) {
      return null;
    }

    final publishedPayload = json['publishedPayload'];
    final payloadMap = publishedPayload is Map
        ? Map<String, dynamic>.from(publishedPayload)
        : null;

    final title =
        (json['title'] ?? payloadMap?['headline'] ?? '').toString().trim();
    if (title.isEmpty || title.toLowerCase() == 'coming') return null;

    final id = (json['id'] ?? '$itemType-$title').toString().trim();
    if (id.isEmpty) return null;

    final rawHighlights = payloadMap?['highlights'];
    final highlights = rawHighlights is List
        ? rawHighlights
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];

    final posRaw = json['position'];
    final position = posRaw is num
        ? posRaw.toInt()
        : int.tryParse(posRaw?.toString() ?? '') ?? 999;

    return HomeCmsBlockModel(
      id: id,
      contentType: itemType.isEmpty ? 'CUSTOM' : itemType,
      title: title,
      subtitle: (json['subtitle'] ?? payloadMap?['subheadline'] ?? '')
          .toString()
          .trim(),
      badge: (json['badge'] ?? payloadMap?['badge'] ?? '').toString().trim(),
      ctaLabel:
          (json['ctaLabel'] ?? payloadMap?['ctaLabel'] ?? '').toString().trim(),
      ctaUrl: sanitizeCtaUrl(
        (json['ctaUrl'] ?? payloadMap?['ctaUrl'] ?? '').toString(),
      ),
      imageUrl:
          (json['imageUrl'] ?? payloadMap?['imageUrl'] ?? '').toString().trim(),
      position: position,
      highlights: highlights,
    );
  }

  static List<HomeCmsBlock> parseList(
    dynamic rawList, {
    String? expectedType,
  }) {
    if (rawList is! List) return const <HomeCmsBlock>[];
    final items = <HomeCmsBlock>[];
    final seenIds = <String>{};
    for (final entry in rawList) {
      if (entry is Map) {
        final model = tryFromJson(
          Map<String, dynamic>.from(entry),
          expectedType: expectedType,
        );
        if (model != null && seenIds.add(model.id)) {
          items.add(model);
        }
      }
    }
    items.sort((a, b) => a.position.compareTo(b.position));
    return items;
  }
}

class HomeStorefrontCmsContentModel extends HomeStorefrontCmsContent {
  const HomeStorefrontCmsContentModel({
    super.announcements,
    super.deals,
    super.newLaunches,
    super.sections,
    super.freeDeliveryThreshold,
    super.deliveryCharge,
    super.codEnabled,
    super.codMaxOrderValue,
  });

  factory HomeStorefrontCmsContentModel.fromConfigJson(dynamic data) {
    if (data is! Map) return const HomeStorefrontCmsContentModel();
    final content = data['content'];
    final deliveryCfg =
        data['deliveryConfig'] is Map ? data['deliveryConfig'] as Map : null;
    final paymentCfg =
        data['paymentConfig'] is Map ? data['paymentConfig'] as Map : null;
    final rawThreshold = deliveryCfg?['freeShippingThreshold'];
    final double? freeThreshold =
        rawThreshold is num ? rawThreshold.toDouble() : null;
    final rawCharge = deliveryCfg?['defaultShippingCharge'];
    final double? deliveryCharge =
        rawCharge is num ? rawCharge.toDouble() : null;
    final codEnabled = paymentCfg?['codEnabled'] != false;
    final codMax =
        (paymentCfg?['codMaxOrderValue'] as num?)?.toDouble() ?? 50000;

    return HomeStorefrontCmsContentModel(
      announcements: content is Map
          ? HomeCmsBlockModel.parseList(
              content['announcements'],
              expectedType: 'ANNOUNCEMENT',
            )
          : const <HomeCmsBlock>[],
      deals: const <HomeCmsBlock>[],
      newLaunches: const <HomeCmsBlock>[],
      sections: const <HomeCmsBlock>[],
      freeDeliveryThreshold: freeThreshold,
      deliveryCharge: deliveryCharge,
      codEnabled: codEnabled,
      codMaxOrderValue: codMax > 0 ? codMax : 50000,
    );
  }
}
