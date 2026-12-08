import 'package:equatable/equatable.dart';
import '../../../products/domain/entities/product_entities.dart';

/// Promotional banner configured in Storefront Config (`/api/v1/config/store`).
class HomeBanner extends Equatable {
  final String id;
  final String badge;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final String ctaUrl;
  final String imageUrl;
  final String desktopImageUrl;
  final String mobileImageUrl;
  final int position;

  const HomeBanner({
    required this.id,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.ctaUrl,
    required this.imageUrl,
    this.desktopImageUrl = '',
    this.mobileImageUrl = '',
    this.position = 999,
  });

  @override
  List<Object?> get props => [
        id,
        badge,
        title,
        subtitle,
        ctaLabel,
        ctaUrl,
        imageUrl,
        desktopImageUrl,
        mobileImageUrl,
        position,
      ];
}

/// Active category node for Quick Category strip and Explore Categories grid.
class HomeCategory extends Equatable {
  final String id;
  final String name;
  final String slug;
  final String imageUrl;
  final int productCount;
  final int subcategoryCount;
  final int sortOrder;
  final String? mainCategoryId;
  final String? mainCategorySlug;

  const HomeCategory({
    required this.id,
    required this.name,
    required this.slug,
    this.imageUrl = '',
    this.productCount = 0,
    this.subcategoryCount = 0,
    this.sortOrder = 0,
    this.mainCategoryId,
    this.mainCategorySlug,
  });

  String? get countLabel {
    if (productCount > 0) {
      return '$productCount ${productCount == 1 ? 'product' : 'products'}';
    }
    if (subcategoryCount > 0) {
      return '$subcategoryCount ${subcategoryCount == 1 ? 'type' : 'types'}';
    }
    return null;
  }

  @override
  List<Object?> get props => [
        id,
        name,
        slug,
        imageUrl,
        productCount,
        subcategoryCount,
        sortOrder,
        mainCategoryId,
        mainCategorySlug,
      ];
}

/// Storefront visible SKU card entity mapped from `/api/v1/products`, `/deals`, or `/new-launches`.
class HomeProduct extends Equatable {
  final String id;
  final String name;
  final String slug;
  final String brand;
  final String imageUrl;
  final double price;
  final double mrp;
  final int discountPercent;
  final double rating;
  final int reviewCount;
  final String unit;
  final int availableStock;
  final bool inStock;
  final bool isAsap60;
  final bool isBestSeller;
  final bool isDealOfTheDay;
  final bool isNewLaunch;
  final String categoryName;
  final String categorySlug;
  final int moq;
  final int? maxOrderQuantity;
  final bool hasMultipleVariants;
  final String? defaultVariantId;
  final String vendorId;
  final String vendorName;
  final int rewardPointsPerUnit;
  final List<String> imageUrls;
  final List<BulkPricingTier> bulkPricing;
  final int variantCount;
  final bool allVariantsOutOfStock;
  final String specSubtitle;
  final double gstRate;
  final List<String> deliverySpeedAvailable;
  final DateTime? dealStartDate;
  final DateTime? dealEndDate;

  const HomeProduct({
    required this.id,
    required this.name,
    required this.slug,
    required this.price,
    required this.mrp,
    required this.unit,
    this.brand = '',
    this.imageUrl = '',
    this.imageUrls = const [],
    this.discountPercent = 0,
    this.rating = 0,
    this.reviewCount = 0,
    this.availableStock = 0,
    this.inStock = true,
    this.isAsap60 = false,
    this.isBestSeller = false,
    this.isDealOfTheDay = false,
    this.isNewLaunch = false,
    this.categoryName = '',
    this.categorySlug = '',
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
    this.dealStartDate,
    this.dealEndDate,
  });

  bool get isEffectivelyOutOfStock =>
      !inStock || availableStock <= 0 || allVariantsOutOfStock;

  bool get hasValidDiscount => discountPercent > 0 && mrp > price && price > 0;

  bool isActiveDealAt(DateTime now) {
    if (!inStock) return false;
    if (!(isDealOfTheDay || (discountPercent >= 10 && mrp > price))) {
      return false;
    }
    if (dealStartDate != null && dealStartDate!.isAfter(now)) return false;
    if (dealEndDate != null && !dealEndDate!.isAfter(now)) return false;
    return true;
  }

  @override
  List<Object?> get props => [
        id,
        name,
        slug,
        brand,
        imageUrl,
        price,
        mrp,
        discountPercent,
        rating,
        reviewCount,
        unit,
        availableStock,
        inStock,
        isAsap60,
        isBestSeller,
        isDealOfTheDay,
        isNewLaunch,
      ];
}

/// Active promotional New Launch collection (`/api/v1/new-launches`).
class HomeNewLaunchCollection extends Equatable {
  final String id;
  final String title;
  final String slug;
  final String imageUrl;
  final int productCount;
  final int displayOrder;
  final List<HomeProduct> products;

  const HomeNewLaunchCollection({
    required this.id,
    required this.title,
    required this.slug,
    this.imageUrl = '',
    this.productCount = 0,
    this.displayOrder = 0,
    this.products = const [],
  });

  @override
  List<Object?> get props =>
      [id, title, slug, imageUrl, productCount, displayOrder, products];
}

/// Active storefront coupon / promotional offer (`/api/v1/deals`).
class HomeDealOffer extends Equatable {
  final String id;
  final String code;
  final String title;
  final String description;
  final DateTime? startDate;
  final DateTime? endDate;
  final List<String> applicableProductIds;

  const HomeDealOffer({
    required this.id,
    required this.code,
    required this.title,
    this.description = '',
    this.startDate,
    this.endDate,
    this.applicableProductIds = const [],
  });

  bool isCurrentlyActive(DateTime now) {
    if (startDate != null && startDate!.isAfter(now)) return false;
    if (endDate != null && !endDate!.isAfter(now)) return false;
    return true;
  }

  @override
  List<Object?> get props =>
      [id, code, title, description, startDate, endDate, applicableProductIds];
}

/// Customer selected delivery location / address summary displayed in Top App Bar.
class HomeDeliveryLocation extends Equatable {
  final String? id;
  final String label;
  final String city;
  final String pincode;
  final String locality;
  final int? etaMinutes;
  final String etaText;
  final bool isServiceable;
  final String? fullAddress;
  final bool hasSelection;

  const HomeDeliveryLocation({
    this.id,
    required this.label,
    this.city = '',
    this.pincode = '',
    this.locality = '',
    this.etaMinutes,
    this.etaText = '',
    this.isServiceable = true,
    this.fullAddress,
    this.hasSelection = true,
  });

  const HomeDeliveryLocation.unselected()
      : id = null,
        label = 'Select Location',
        city = '',
        pincode = '',
        locality = '',
        etaMinutes = null,
        etaText = '',
        isServiceable = true,
        fullAddress = null,
        hasSelection = false;

  String get shortDisplayText {
    if (!hasSelection) return 'Select Location';
    if (city.isNotEmpty && pincode.isNotEmpty) return '$city • $pincode';
    if (pincode.isNotEmpty) return pincode;
    if (label.isNotEmpty) return label;
    return 'Select Location';
  }

  String? get compactEtaBadge {
    if (!hasSelection) return null;
    if (!isServiceable) return 'Check area';
    if (etaMinutes != null && etaMinutes! > 0) return '${etaMinutes}m';
    if (etaText.trim().isNotEmpty) return etaText.trim();
    return null;
  }

  @override
  List<Object?> get props => [
        id,
        label,
        city,
        pincode,
        locality,
        etaMinutes,
        etaText,
        isServiceable,
        fullAddress,
        hasSelection,
      ];
}

/// Published Admin Website Content block (`ANNOUNCEMENT`, `DEAL`, `NEW_LAUNCH`, `HOMEPAGE_SECTION`).
class HomeCmsBlock extends Equatable {
  final String id;
  final String contentType;
  final String title;
  final String subtitle;
  final String badge;
  final String ctaLabel;
  final String ctaUrl;
  final String imageUrl;
  final int position;
  final List<String> highlights;

  const HomeCmsBlock({
    required this.id,
    required this.contentType,
    required this.title,
    this.subtitle = '',
    this.badge = '',
    this.ctaLabel = '',
    this.ctaUrl = '',
    this.imageUrl = '',
    this.position = 999,
    this.highlights = const [],
  });

  @override
  List<Object?> get props => [
        id,
        contentType,
        title,
        subtitle,
        badge,
        ctaLabel,
        ctaUrl,
        imageUrl,
        position,
        highlights,
      ];
}

/// Container holding all published Admin Website Content sections from `/api/v1/config/store`.
class HomeStorefrontCmsContent extends Equatable {
  final List<HomeCmsBlock> announcements;
  final List<HomeCmsBlock> deals;
  final List<HomeCmsBlock> newLaunches;
  final List<HomeCmsBlock> sections;
  final double? freeDeliveryThreshold;
  final double? deliveryCharge;
  final bool codEnabled;
  final double codMaxOrderValue;

  const HomeStorefrontCmsContent({
    this.announcements = const [],
    this.deals = const [],
    this.newLaunches = const [],
    this.sections = const [],
    this.freeDeliveryThreshold,
    this.deliveryCharge,
    this.codEnabled = true,
    this.codMaxOrderValue = 50000,
  });

  bool get isEmpty =>
      announcements.isEmpty &&
      deals.isEmpty &&
      newLaunches.isEmpty &&
      sections.isEmpty;

  @override
  List<Object?> get props => [
        announcements,
        deals,
        newLaunches,
        sections,
        freeDeliveryThreshold,
        deliveryCharge,
        codEnabled,
        codMaxOrderValue,
      ];
}
