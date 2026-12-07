import '../../../addresses/domain/entities/address_entities.dart';

enum CheckoutDeliverySpeed {
  asap60,
  standard;

  String get backendValue => switch (this) {
        CheckoutDeliverySpeed.asap60 => 'ASAP_60',
        CheckoutDeliverySpeed.standard => 'STANDARD',
      };

  String get label => switch (this) {
        CheckoutDeliverySpeed.asap60 => 'Express 60-Min Delivery',
        CheckoutDeliverySpeed.standard => 'Scheduled Standard Delivery',
      };
}

class CheckoutCoupon {
  final String code;
  final String description;
  final String discountType;
  final double discountValue;
  final double minOrderValue;
  final double? maxDiscount;

  const CheckoutCoupon({
    required this.code,
    this.description = '',
    required this.discountType,
    required this.discountValue,
    this.minOrderValue = 0,
    this.maxDiscount,
  });
}

class CheckoutLineItem {
  final String productId;
  final String? variantId;
  final String sku;
  final String name;
  final String brand;
  final String imageUrl;
  final String unit;
  final int quantity;
  final double unitPrice;
  final double mrp;
  final double gstRate;
  final double gstAmount;
  final double totalAmount;
  final String vendorId;
  final String vendorName;
  final int rewardPointsPerUnit;
  final int totalEstimatedRewardPoints;

  const CheckoutLineItem({
    required this.productId,
    this.variantId,
    this.sku = '',
    required this.name,
    this.brand = '',
    this.imageUrl = '',
    this.unit = 'unit',
    required this.quantity,
    required this.unitPrice,
    this.mrp = 0,
    this.gstRate = 18,
    this.gstAmount = 0,
    required this.totalAmount,
    required this.vendorId,
    this.vendorName = 'Buildora Verified Supplier',
    this.rewardPointsPerUnit = 0,
    this.totalEstimatedRewardPoints = 0,
  });
}

class CheckoutVendorGroup {
  final String vendorId;
  final String vendorName;
  final String vendorCity;
  final bool vendorVerified;
  final String pickupWarehouseId;
  final String pickupLocationLabel;
  final String pickupCity;
  final double vendorSubtotal;
  final int itemCount;
  final String estimatedDeliveryTime;
  final List<CheckoutLineItem> items;

  const CheckoutVendorGroup({
    required this.vendorId,
    required this.vendorName,
    this.vendorCity = '',
    this.vendorVerified = true,
    this.pickupWarehouseId = '',
    this.pickupLocationLabel = '',
    this.pickupCity = '',
    required this.vendorSubtotal,
    required this.itemCount,
    this.estimatedDeliveryTime = '',
    required this.items,
  });
}

class CheckoutSummaryBreakdown {
  final double subtotal;
  final double itemDiscount;
  final double discountedSubtotal;
  final double couponDiscount;
  final double deliveryFee;
  final double handlingFee;
  final double unloadingFee;
  final double gstTotal;
  final double walletUsed;
  final double grandTotal;
  final double payableAmount;
  final int itemCount;
  final int estimatedRewardPoints;

  const CheckoutSummaryBreakdown({
    required this.subtotal,
    this.itemDiscount = 0,
    required this.discountedSubtotal,
    this.couponDiscount = 0,
    this.deliveryFee = 0,
    this.handlingFee = 0,
    this.unloadingFee = 0,
    this.gstTotal = 0,
    this.walletUsed = 0,
    required this.grandTotal,
    required this.payableAmount,
    required this.itemCount,
    this.estimatedRewardPoints = 0,
  });
}

class CheckoutCodConfig {
  final bool codEnabled;
  final double codMaxOrderValue;

  const CheckoutCodConfig({
    this.codEnabled = true,
    this.codMaxOrderValue = 50000,
  });

  bool canUseCod(double payableAmount) =>
      codEnabled &&
      (codMaxOrderValue <= 0 || payableAmount <= codMaxOrderValue);
}

class CheckoutWalletConfig {
  final double availableBalance;
  final double eligibleAmount;
  final double appliedAmount;
  final double remainingPayable;
  final bool fullWalletCovered;
  final String currency;

  const CheckoutWalletConfig({
    this.availableBalance = 0,
    this.eligibleAmount = 0,
    this.appliedAmount = 0,
    this.remainingPayable = 0,
    this.fullWalletCovered = false,
    this.currency = 'INR',
  });
}

class CheckoutValidationSnapshot {
  final bool isValid;
  final List<String> errors;
  final CheckoutSummaryBreakdown? summary;
  final List<CheckoutVendorGroup> vendorGroups;
  final List<CheckoutLineItem> validatedItems;
  final PincodeServiceabilityInfo? serviceability;
  final CheckoutCodConfig codConfig;
  final CheckoutWalletConfig? walletConfig;
  final CheckoutCoupon? coupon;
  final CheckoutDeliverySpeed deliverySpeed;
  final double payableAmount;
  final int estimatedRewardPoints;

  const CheckoutValidationSnapshot({
    required this.isValid,
    this.errors = const [],
    this.summary,
    this.vendorGroups = const [],
    this.validatedItems = const [],
    this.serviceability,
    this.codConfig = const CheckoutCodConfig(),
    this.walletConfig,
    this.coupon,
    this.deliverySpeed = CheckoutDeliverySpeed.asap60,
    this.payableAmount = 0,
    this.estimatedRewardPoints = 0,
  });
}

class CheckoutSubmittedOrder {
  final String id;
  final String orderNumber;
  final String status;
  final String paymentMethod;
  final String paymentStatus;
  final double payableAmount;
  final String estimatedDeliveryTime;
  final int vendorGroupCount;
  final bool duplicatePrevented;

  const CheckoutSubmittedOrder({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.payableAmount,
    this.estimatedDeliveryTime = '',
    this.vendorGroupCount = 1,
    this.duplicatePrevented = false,
  });
}
