import '../../../home/data/models/home_models.dart';
import '../../../home/domain/entities/home_entities.dart';
import '../../domain/entities/deal_entities.dart';

class DealCouponModel extends DealCoupon {
  const DealCouponModel({
    required super.id,
    required super.code,
    required super.title,
    super.description,
    super.discountType,
    super.discountValue,
    super.minOrderValue,
    super.maxDiscount,
    super.expiryDate,
    super.minMembershipTier,
    super.isExpired,
    super.isEligible,
    super.eligibilityReason,
  });

  factory DealCouponModel.fromJson(Map<String, dynamic> json) {
    final code = (json['code'] ?? '').toString().trim().toUpperCase();
    return DealCouponModel(
      id: (json['id'] ?? code).toString(),
      code: code,
      title: (json['title'] ?? code).toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      discountType: (json['discountType'] ?? 'FIXED').toString().toUpperCase(),
      discountValue: (json['discountValue'] as num?)?.toDouble() ?? 0,
      minOrderValue: (json['minOrderValue'] as num?)?.toDouble() ?? 0,
      maxDiscount: (json['maxDiscount'] as num?)?.toDouble(),
      expiryDate: json['expiryDate'] != null
          ? DateTime.tryParse(json['expiryDate'].toString())
          : null,
      minMembershipTier: json['minMembershipTier']?.toString(),
      isExpired: json['isExpired'] as bool? ?? false,
      isEligible: json['isEligible'] as bool? ?? true,
      eligibilityReason: json['eligibilityReason']?.toString(),
    );
  }
}

class DealPromotionModel extends DealPromotion {
  const DealPromotionModel({
    required super.id,
    super.vendorId,
    required super.title,
    super.description,
    super.bannerText,
    super.discountType,
    super.discountValue,
    super.startDate,
    super.endDate,
    super.applicableProductIds,
    super.minMembershipTier,
    super.isExpired,
    super.isEligible,
    super.eligibilityReason,
  });

  factory DealPromotionModel.fromJson(Map<String, dynamic> json) {
    final rawIds = json['applicableProductIds'];
    final ids = rawIds is List
        ? rawIds.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    final dType = (json['discountType'] ??
            (json['discountPercent'] != null ? 'PERCENTAGE' : 'FLAT'))
        .toString()
        .toUpperCase();
    final dVal = ((json['discountValue'] ?? json['discountPercent']) as num?)
            ?.toDouble() ??
        0;

    return DealPromotionModel(
      id: (json['id'] ?? json['title'] ?? '').toString(),
      vendorId: (json['vendorId'] ?? '').toString(),
      title: (json['title'] ?? 'Promotional Offer').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      bannerText: (json['bannerText'] ?? '').toString().trim(),
      discountType: dType,
      discountValue: dVal,
      startDate: json['startDate'] != null
          ? DateTime.tryParse(json['startDate'].toString())
          : null,
      endDate: json['endDate'] != null
          ? DateTime.tryParse(json['endDate'].toString())
          : null,
      applicableProductIds: ids,
      minMembershipTier: json['minMembershipTier']?.toString(),
      isExpired: json['isExpired'] as bool? ?? false,
      isEligible: json['isEligible'] as bool? ?? true,
      eligibilityReason: json['eligibilityReason']?.toString(),
    );
  }
}

class DealsCatalogDataModel extends DealsCatalogData {
  const DealsCatalogDataModel({
    super.coupons,
    super.promotions,
    super.dealsContent,
    super.products,
  });

  factory DealsCatalogDataModel.fromJson(Map<String, dynamic> json) {
    final coupons =
        (json['coupons'] is List ? json['coupons'] as List : const [])
            .whereType<Map>()
            .map((e) => DealCouponModel.fromJson(Map<String, dynamic>.from(e)))
            .where((c) => c.code.isNotEmpty)
            .toList();

    final promotions = (json['promotions'] is List
            ? json['promotions'] as List
            : const [])
        .whereType<Map>()
        .map((e) => DealPromotionModel.fromJson(Map<String, dynamic>.from(e)))
        .where((p) => p.title.isNotEmpty)
        .toList();

    final products = (json['products'] is List
            ? json['products'] as List
            : const [])
        .whereType<Map>()
        .map((e) => HomeProductModel.tryFromJson(Map<String, dynamic>.from(e)))
        .whereType<HomeProduct>()
        .toList();

    final dealsContent = HomeCmsBlockModel.parseList(
      json['dealsContent'],
      expectedType: 'DEAL',
    );

    return DealsCatalogDataModel(
      coupons: coupons,
      promotions: promotions,
      dealsContent: dealsContent,
      products: products,
    );
  }
}

class DealOfferDetailModel extends DealOfferDetail {
  const DealOfferDetailModel({
    required super.offerType,
    super.coupon,
    super.promotion,
    super.applicableProducts,
  });

  factory DealOfferDetailModel.fromJson(Map<String, dynamic> json) {
    final type = (json['offerType'] ?? 'COUPON').toString().toUpperCase();
    final rawOffer = json['offer'] is Map
        ? Map<String, dynamic>.from(json['offer'] as Map)
        : const <String, dynamic>{};
    final productsRaw = json['applicableProducts'];
    final products = (productsRaw is List ? productsRaw : const [])
        .whereType<Map>()
        .map((e) => HomeProductModel.tryFromJson(Map<String, dynamic>.from(e)))
        .whereType<HomeProduct>()
        .toList();

    return DealOfferDetailModel(
      offerType: type,
      coupon: type == 'COUPON' && rawOffer.isNotEmpty
          ? DealCouponModel.fromJson(rawOffer)
          : null,
      promotion: type == 'PROMOTION' && rawOffer.isNotEmpty
          ? DealPromotionModel.fromJson(rawOffer)
          : null,
      applicableProducts: products,
    );
  }
}

class DealOfferValidationResultModel extends DealOfferValidationResult {
  const DealOfferValidationResultModel({
    required super.valid,
    required super.offerType,
    super.code,
    super.promotionId,
    super.discountAmount,
    super.finalSubtotal,
    super.message,
    super.reason,
    super.requiresMembershipTier,
  });

  factory DealOfferValidationResultModel.fromJson(Map<String, dynamic> json) {
    return DealOfferValidationResultModel(
      valid: json['valid'] as bool? ?? false,
      offerType: (json['offerType'] ?? 'COUPON').toString().toUpperCase(),
      code: json['code']?.toString(),
      promotionId: json['promotionId']?.toString(),
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0,
      finalSubtotal: (json['finalSubtotal'] as num?)?.toDouble() ?? 0,
      message: json['message']?.toString(),
      reason: json['reason']?.toString(),
      requiresMembershipTier: json['requiresMembershipTier']?.toString(),
    );
  }
}
