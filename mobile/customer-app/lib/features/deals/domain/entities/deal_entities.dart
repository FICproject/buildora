import 'package:equatable/equatable.dart';
import '../../../home/domain/entities/home_entities.dart';

/// Active coupon configured by Platform Admin with optional Membership tier gating.
class DealCoupon extends Equatable {
  final String id;
  final String code;
  final String title;
  final String description;
  final String discountType;
  final double discountValue;
  final double minOrderValue;
  final double? maxDiscount;
  final DateTime? expiryDate;
  final String? minMembershipTier;
  final bool isExpired;
  final bool isEligible;
  final String? eligibilityReason;

  const DealCoupon({
    required this.id,
    required this.code,
    required this.title,
    this.description = '',
    this.discountType = 'FIXED',
    this.discountValue = 0,
    this.minOrderValue = 0,
    this.maxDiscount,
    this.expiryDate,
    this.minMembershipTier,
    this.isExpired = false,
    this.isEligible = true,
    this.eligibilityReason,
  });

  String get discountBadge {
    if (discountValue <= 0) return 'OFFER';
    if (discountType.toUpperCase() == 'PERCENTAGE') {
      return '${discountValue.round()}% OFF';
    }
    return '₹${discountValue.round()} OFF';
  }

  @override
  List<Object?> get props => [
        id,
        code,
        title,
        discountType,
        discountValue,
        minOrderValue,
        maxDiscount,
        expiryDate,
        minMembershipTier,
        isExpired,
        isEligible,
      ];
}

/// Active vendor or platform promotional campaign (`/api/v1/deals`).
class DealPromotion extends Equatable {
  final String id;
  final String vendorId;
  final String title;
  final String description;
  final String bannerText;
  final String discountType;
  final double discountValue;
  final DateTime? startDate;
  final DateTime? endDate;
  final List<String> applicableProductIds;
  final String? minMembershipTier;
  final bool isExpired;
  final bool isEligible;
  final String? eligibilityReason;

  const DealPromotion({
    required this.id,
    this.vendorId = '',
    required this.title,
    this.description = '',
    this.bannerText = '',
    this.discountType = 'PERCENTAGE',
    this.discountValue = 0,
    this.startDate,
    this.endDate,
    this.applicableProductIds = const [],
    this.minMembershipTier,
    this.isExpired = false,
    this.isEligible = true,
    this.eligibilityReason,
  });

  String get discountBadge {
    if (bannerText.trim().isNotEmpty) return bannerText.trim();
    if (discountValue <= 0) return 'SPECIAL OFFER';
    if (discountType.toUpperCase() == 'PERCENTAGE') {
      return '${discountValue.round()}% OFF';
    }
    return '₹${discountValue.round()} OFF';
  }

  @override
  List<Object?> get props => [
        id,
        vendorId,
        title,
        bannerText,
        discountType,
        discountValue,
        startDate,
        endDate,
        applicableProductIds,
        minMembershipTier,
        isExpired,
        isEligible,
      ];
}

/// Aggregated payload for the Deals & Offers Hub.
class DealsCatalogData extends Equatable {
  final List<DealCoupon> coupons;
  final List<DealPromotion> promotions;
  final List<HomeCmsBlock> dealsContent;
  final List<HomeProduct> products;

  const DealsCatalogData({
    this.coupons = const [],
    this.promotions = const [],
    this.dealsContent = const [],
    this.products = const [],
  });

  bool get isEmpty =>
      coupons.isEmpty &&
      promotions.isEmpty &&
      dealsContent.isEmpty &&
      products.isEmpty;

  @override
  List<Object?> get props => [coupons, promotions, dealsContent, products];
}

/// Detail response for `/api/v1/deals/:idOrCode`.
class DealOfferDetail extends Equatable {
  final String offerType;
  final DealCoupon? coupon;
  final DealPromotion? promotion;
  final List<HomeProduct> applicableProducts;

  const DealOfferDetail({
    required this.offerType,
    this.coupon,
    this.promotion,
    this.applicableProducts = const [],
  });

  @override
  List<Object?> get props => [offerType, coupon, promotion, applicableProducts];
}

/// Server-side offer validation outcome returned by `POST /api/v1/offers/validate`.
class DealOfferValidationResult extends Equatable {
  final bool valid;
  final String offerType;
  final String? code;
  final String? promotionId;
  final double discountAmount;
  final double finalSubtotal;
  final String? message;
  final String? reason;
  final String? requiresMembershipTier;

  const DealOfferValidationResult({
    required this.valid,
    required this.offerType,
    this.code,
    this.promotionId,
    this.discountAmount = 0,
    this.finalSubtotal = 0,
    this.message,
    this.reason,
    this.requiresMembershipTier,
  });

  @override
  List<Object?> get props => [
        valid,
        offerType,
        code,
        promotionId,
        discountAmount,
        finalSubtotal,
        message,
        reason,
        requiresMembershipTier,
      ];
}
