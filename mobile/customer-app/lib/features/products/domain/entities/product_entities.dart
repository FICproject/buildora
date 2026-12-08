/// Option inside a customizable product attribute (e.g., Pack Size, Thickness, Color).
class ProductAttributeOption {
  final String value;
  final String label;
  final String? colorHex;

  const ProductAttributeOption({
    required this.value,
    required this.label,
    this.colorHex,
  });
}

/// Dynamic variant attribute group (supports pills, color_swatches, dropdown, radio, cards).
class ProductAttributeGroup {
  final String id;
  final String name;
  final String uiType;
  final List<ProductAttributeOption> options;
  final bool required;

  const ProductAttributeGroup({
    required this.id,
    required this.name,
    this.uiType = 'cards',
    this.options = const [],
    this.required = false,
  });
}

/// Purchasable SKU variant with backend price, MRP, stock availability, and optional image.
class ProductVariantItem {
  final String id;
  final String sku;
  final String name;
  final String unit;
  final Map<String, String> attributes;
  final double price;
  final double mrp;
  final int? stock;
  final bool inStock;
  final bool isAvailable;
  final String status;
  final String imageUrl;
  final int moq;
  final int? rewardPointsPerUnit;

  const ProductVariantItem({
    required this.id,
    this.sku = '',
    required this.name,
    this.unit = '',
    this.attributes = const {},
    required this.price,
    this.mrp = 0,
    this.stock,
    this.inStock = true,
    this.isAvailable = true,
    this.status = 'ACTIVE',
    this.imageUrl = '',
    this.moq = 1,
    this.rewardPointsPerUnit,
  });

  bool get isCombinable => isAvailable && status.toUpperCase() != 'INACTIVE';

  bool get hasStock => isCombinable && inStock && (stock == null || stock! > 0);

  int get discountPercent {
    if (mrp <= price || mrp <= 0) return 0;
    return (((mrp - price) / mrp) * 100).round();
  }
}

/// Structured specification key-value row displayed in Mobile Product Specifications.
class ProductSpecEntry {
  final String label;
  final String value;

  const ProductSpecEntry({required this.label, required this.value});
}

/// Expandable FAQ pair submitted by the vendor.
class ProductFaqItem {
  final String id;
  final String question;
  final String answer;

  const ProductFaqItem({
    required this.id,
    required this.question,
    required this.answer,
  });
}

/// Bulk tier informational pricing shown when vendor configured `bulkPricing`.
class BulkPricingTier {
  final int minQuantity;
  final double discountPercentage;
  final double unitPrice;

  const BulkPricingTier({
    required this.minQuantity,
    required this.discountPercentage,
    required this.unitPrice,
  });
}

/// Structured vendor Return & Exchange policy plus mandatory BUILDORA consumer protection note.
class ProductReturnPolicyInfo {
  static const String defaultPlatformMandatoryNote =
      'Mandatory BUILDORA Platform Protection: Transit-damaged, defective, expired, '
      'or incorrect items delivered are eligible for return/replacement within '
      '48 hours of delivery regardless of seller preference.';

  final String policyType;
  final String policyLabel;
  final int? returnWindowDays;
  final int? exchangeWindowDays;
  final String returnEligibilityConditions;
  final String exchangeEligibilityConditions;
  final List<String> acceptedReasons;
  final String productConditionRequirements;
  final String packagingRequirements;
  final String additionalInstructions;
  final String platformMandatoryNote;

  const ProductReturnPolicyInfo({
    required this.policyType,
    required this.policyLabel,
    this.returnWindowDays,
    this.exchangeWindowDays,
    this.returnEligibilityConditions = '',
    this.exchangeEligibilityConditions = '',
    this.acceptedReasons = const [],
    this.productConditionRequirements = '',
    this.packagingRequirements = '',
    this.additionalInstructions = '',
    this.platformMandatoryNote = defaultPlatformMandatoryNote,
  });

  bool get allowsReturn =>
      policyType == 'RETURN_AND_EXCHANGE' || policyType == 'RETURN_ONLY';

  bool get allowsExchange =>
      policyType == 'RETURN_AND_EXCHANGE' || policyType == 'EXCHANGE_ONLY';
}

/// Availability status derived cleanly from backend stock & variant state.
enum ProductAvailabilityStatus {
  inStock,
  lowStock,
  outOfStock,
  unavailable,
}

/// Backend-resolved delivery configuration & zone eligibility metadata for PDP.
class ProductDeliveryMeta {
  final double? freeDeliveryThreshold;
  final double? productFreeDeliveryThreshold;
  final double? deliveryCharge;
  final bool isFreeDeliveryEligible;
  final List<String> deliveryRestrictions;
  final bool? codEnabled;
  final double? codMaxOrderValue;
  final String? assignedWarehouse;
  final String? warehouseId;
  final String? warehouseCity;
  final bool? isServiceable;
  final int? etaMinutes;
  final String? etaText;
  final String? deliveryMessage;

  const ProductDeliveryMeta({
    this.freeDeliveryThreshold,
    this.productFreeDeliveryThreshold,
    this.deliveryCharge,
    this.isFreeDeliveryEligible = true,
    this.deliveryRestrictions = const [],
    this.codEnabled,
    this.codMaxOrderValue,
    this.assignedWarehouse,
    this.warehouseId,
    this.warehouseCity,
    this.isServiceable,
    this.etaMinutes,
    this.etaText,
    this.deliveryMessage,
  });
}

/// Complete customer-facing Product Detail entity synchronized with `GET /api/v1/products/:slug`.
class ProductDetail {
  final String id;
  final String slug;
  final String sku;
  final String name;
  final String brand;
  final String brandSlug;
  final String mainCategoryId;
  final String mainCategorySlug;
  final String mainCategoryName;
  final String childCategoryId;
  final String childCategorySlug;
  final String childCategoryName;
  final String productTypeId;
  final String productTypeSlug;
  final String productTypeName;
  final List<String> imageUrls;
  final double price;
  final double mrp;
  final int discount;
  final double? gstRate;
  final int moq;
  final int rewardPointsPerUnit;
  final String unit;
  final String packSize;
  final int availableStock;
  final bool inStock;
  final double? rating;
  final int reviewCount;
  final List<String> deliverySpeedAvailable;
  final String shortDescription;
  final String description;
  final String descriptionHtml;
  final List<String> highlights;
  final List<String> applications;
  final List<String> installationTips;
  final List<String> safetyInstructions;
  final List<ProductSpecEntry> specifications;
  final List<ProductFaqItem> faqs;
  final ProductReturnPolicyInfo? returnExchangePolicy;
  final String returnPolicyText;
  final String vendorId;
  final String vendorName;
  final String vendorCity;
  final bool vendorVerified;
  final List<ProductAttributeGroup> attributes;
  final List<ProductVariantItem> variants;
  final List<BulkPricingTier> bulkPricing;
  final ProductDeliveryMeta? deliveryInfo;
  final DateTime fetchedAt;

  const ProductDetail({
    required this.id,
    required this.slug,
    this.sku = '',
    required this.name,
    this.brand = '',
    this.brandSlug = '',
    this.mainCategoryId = '',
    this.mainCategorySlug = '',
    this.mainCategoryName = '',
    this.childCategoryId = '',
    this.childCategorySlug = '',
    this.childCategoryName = '',
    this.productTypeId = '',
    this.productTypeSlug = '',
    this.productTypeName = '',
    this.imageUrls = const [],
    required this.price,
    this.mrp = 0,
    this.discount = 0,
    this.gstRate,
    this.moq = 1,
    this.rewardPointsPerUnit = 0,
    this.unit = '',
    this.packSize = '',
    this.availableStock = 0,
    this.inStock = true,
    this.rating,
    this.reviewCount = 0,
    this.deliverySpeedAvailable = const [],
    this.shortDescription = '',
    this.description = '',
    this.descriptionHtml = '',
    this.highlights = const [],
    this.applications = const [],
    this.installationTips = const [],
    this.safetyInstructions = const [],
    this.specifications = const [],
    this.faqs = const [],
    this.returnExchangePolicy,
    this.returnPolicyText = '',
    this.vendorId = '',
    this.vendorName = '',
    this.vendorCity = '',
    this.vendorVerified = false,
    this.attributes = const [],
    this.variants = const [],
    this.bulkPricing = const [],
    this.deliveryInfo,
    required this.fetchedAt,
  });

  bool get isStale =>
      DateTime.now().difference(fetchedAt) >= const Duration(minutes: 2);

  bool get isAsap60 => deliverySpeedAvailable.contains('ASAP_60');

  /// Matches exact attribute combination on active variants.
  ProductVariantItem? findExactVariantForAttributes(
    Map<String, String> attrs,
  ) {
    if (variants.isEmpty || attrs.isEmpty) return null;
    for (final v in variants) {
      if (v.attributes.isEmpty) continue;
      final matchesAll = attrs.entries.every(
        (e) => v.attributes[e.key]?.toLowerCase() == e.value.toLowerCase(),
      );
      if (matchesAll) return v;
    }
    return null;
  }

  /// Picks the best initial variant (preferring active + in-stock, then combinable, then first).
  ProductVariantItem? findPreferredInitialVariant() {
    if (variants.isEmpty) return null;
    for (final v in variants) {
      if (v.hasStock) return v;
    }
    for (final v in variants) {
      if (v.isCombinable) return v;
    }
    return variants.first;
  }

  /// Resolves closest available variant matching selected attributes (mirrors Customer Website PDP).
  ProductVariantItem? findBestVariantForAttributes(
    Map<String, String> attrs,
  ) {
    final exact = findExactVariantForAttributes(attrs);
    if (exact != null && exact.isCombinable) return exact;
    if (variants.isEmpty) return null;

    ProductVariantItem? best;
    var maxScore = 0;
    var bestHasStock = false;
    for (final v in variants) {
      if (!v.isCombinable || v.attributes.isEmpty) continue;
      var score = 0;
      for (final entry in attrs.entries) {
        if (v.attributes[entry.key]?.toLowerCase() ==
            entry.value.toLowerCase()) {
          score++;
        }
      }
      if (score > maxScore || (score == maxScore && score > 0 && v.hasStock && !bestHasStock)) {
        maxScore = score;
        best = v;
        bestHasStock = v.hasStock;
      }
    }
    return best ?? exact;
  }

  ProductAvailabilityStatus resolveAvailability(ProductVariantItem? variant) {
    if (variants.isNotEmpty) {
      if (variant == null || !variant.isCombinable) {
        return ProductAvailabilityStatus.unavailable;
      }
      if (!variant.inStock || (variant.stock != null && variant.stock! <= 0)) {
        return ProductAvailabilityStatus.outOfStock;
      }
      if (variant.stock != null && variant.stock! > 0 && variant.stock! <= 5) {
        return ProductAvailabilityStatus.lowStock;
      }
      return ProductAvailabilityStatus.inStock;
    }

    if (!inStock || availableStock <= 0) {
      return ProductAvailabilityStatus.outOfStock;
    }
    if (availableStock <= 5) {
      return ProductAvailabilityStatus.lowStock;
    }
    return ProductAvailabilityStatus.inStock;
  }
}
