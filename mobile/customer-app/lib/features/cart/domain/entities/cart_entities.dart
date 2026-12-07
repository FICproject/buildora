import 'dart:math' as math;

enum CartValidationIssueCode {
  productUnavailable,
  outOfStock,
  variantUnavailable,
  insufficientStock,
  minQuantityAdjusted,
  priceChanged,
  vendorUnavailable,
  unknown,
}

class CartValidationIssue {
  final String productId;
  final String? variantId;
  final CartValidationIssueCode code;
  final String message;
  final double? previousPrice;
  final double? currentPrice;
  final int? availableStock;

  const CartValidationIssue({
    required this.productId,
    this.variantId,
    required this.code,
    required this.message,
    this.previousPrice,
    this.currentPrice,
    this.availableStock,
  });

  String get lineKey => '$productId::${variantId ?? ''}';
}

class CartHandlingBreakdownItem {
  final String type;
  final String title;
  final double amount;
  final String explanation;

  const CartHandlingBreakdownItem({
    required this.type,
    required this.title,
    required this.amount,
    required this.explanation,
  });
}

/// Backend-derived cart summary snapshot cleanly distinguishing estimated
/// totals from confirmed checkout payable amounts.
class CartPriceSummary {
  final double subtotal;
  final double itemDiscount;
  final double discountedSubtotal;
  final double mrpTotal;
  final double mrpSavings;
  final double couponDiscount;
  final double? deliveryFee;
  final double handlingFee;
  final List<CartHandlingBreakdownItem> handlingBreakdown;
  final double gstTotal;
  final double estimatedTotal;
  final double? freeDeliveryThreshold;
  final int itemCount;
  final int estimatedRewardPoints;
  final String deliveryFeeStatus;

  const CartPriceSummary({
    this.subtotal = 0,
    this.itemDiscount = 0,
    this.discountedSubtotal = 0,
    this.mrpTotal = 0,
    this.mrpSavings = 0,
    this.couponDiscount = 0,
    this.deliveryFee,
    this.handlingFee = 0,
    this.handlingBreakdown = const [],
    this.gstTotal = 0,
    this.estimatedTotal = 0,
    this.freeDeliveryThreshold,
    this.itemCount = 0,
    this.estimatedRewardPoints = 0,
    this.deliveryFeeStatus = 'CALCULATED_AT_CHECKOUT',
  });

  bool get isDeliveryCalculatedAtCheckout =>
      deliveryFee == null || deliveryFeeStatus == 'CALCULATED_AT_CHECKOUT';
}

/// Canonical cart line preserving exact product, variant, vendor & stock identity.
class CartItemEntity {
  final String productId;
  final String? variantId;
  final String? variantName;
  final String sku;
  final String name;
  final String slug;
  final String brand;
  final String vendorId;
  final String vendorName;
  final String vendorCity;
  final bool vendorVerified;
  final String imageUrl;
  final String unit;
  final double price;
  final double effectiveUnitPrice;
  final double mrp;
  final double gstRate;
  final int quantity;
  final int moq;
  final int? maxOrderQuantity;
  final int maxStock;
  final double bulkDiscountPercentage;
  final double totalPrice;
  final int rewardPointsPerUnit;
  final bool inStock;
  final bool isAvailable;
  final bool isAsap60;
  final Map<String, String> selectedOptions;
  final double? previousUnitPrice;
  final CartValidationIssueCode? issueCode;
  final String? issueMessage;

  const CartItemEntity({
    required this.productId,
    this.variantId,
    this.variantName,
    this.sku = '',
    required this.name,
    required this.slug,
    this.brand = '',
    this.vendorId = 'vnd-apex-01',
    this.vendorName = 'Buildora Verified Supplier',
    this.vendorCity = '',
    this.vendorVerified = true,
    this.imageUrl = '',
    this.unit = 'unit',
    required this.price,
    required this.effectiveUnitPrice,
    this.mrp = 0,
    this.gstRate = 18,
    required this.quantity,
    this.moq = 1,
    this.maxOrderQuantity,
    this.maxStock = 0,
    this.bulkDiscountPercentage = 0,
    required this.totalPrice,
    this.rewardPointsPerUnit = 0,
    this.inStock = true,
    this.isAvailable = true,
    this.isAsap60 = false,
    this.selectedOptions = const {},
    this.previousUnitPrice,
    this.issueCode,
    this.issueMessage,
  });

  String get lineKey => '$productId::${variantId ?? ''}';

  int get effectiveMaxCap {
    if (maxOrderQuantity != null && maxOrderQuantity! > 0) {
      return math.min(maxStock, maxOrderQuantity!);
    }
    return maxStock;
  }

  int get minDecreaseFloor =>
      math.min(moq < 1 ? 1 : moq, math.max(1, effectiveMaxCap));

  bool get hasPriceChanged =>
      previousUnitPrice != null &&
      (previousUnitPrice! - effectiveUnitPrice).abs() >= 1;

  bool get hasInsufficientStock =>
      isAvailable && effectiveMaxCap > 0 && quantity > effectiveMaxCap;

  bool get isCheckoutReady =>
      isAvailable &&
      inStock &&
      effectiveMaxCap > 0 &&
      quantity <= effectiveMaxCap &&
      quantity >= minDecreaseFloor;

  double get lineMrpTotal =>
      (mrp > effectiveUnitPrice ? mrp : effectiveUnitPrice) * quantity;

  int get totalEstimatedRewardPoints => rewardPointsPerUnit * quantity;

  CartItemEntity copyWith({
    int? quantity,
    double? price,
    double? effectiveUnitPrice,
    double? mrp,
    double? bulkDiscountPercentage,
    double? totalPrice,
    int? rewardPointsPerUnit,
    int? maxStock,
    int? moq,
    int? maxOrderQuantity,
    bool? inStock,
    bool? isAvailable,
    String? vendorId,
    String? vendorName,
    String? vendorCity,
    bool? vendorVerified,
    double? previousUnitPrice,
    bool clearPreviousPrice = false,
    CartValidationIssueCode? issueCode,
    String? issueMessage,
    bool clearIssue = false,
  }) {
    final nextQty = quantity ?? this.quantity;
    final nextUnit = effectiveUnitPrice ?? this.effectiveUnitPrice;
    return CartItemEntity(
      productId: productId,
      variantId: variantId,
      variantName: variantName,
      sku: sku,
      name: name,
      slug: slug,
      brand: brand,
      vendorId: vendorId ?? this.vendorId,
      vendorName: vendorName ?? this.vendorName,
      vendorCity: vendorCity ?? this.vendorCity,
      vendorVerified: vendorVerified ?? this.vendorVerified,
      imageUrl: imageUrl,
      unit: unit,
      price: price ?? this.price,
      effectiveUnitPrice: nextUnit,
      mrp: mrp ?? this.mrp,
      gstRate: gstRate,
      quantity: nextQty,
      moq: moq ?? this.moq,
      maxOrderQuantity: maxOrderQuantity ?? this.maxOrderQuantity,
      maxStock: maxStock ?? this.maxStock,
      bulkDiscountPercentage:
          bulkDiscountPercentage ?? this.bulkDiscountPercentage,
      totalPrice: totalPrice ?? (nextUnit * nextQty),
      rewardPointsPerUnit: rewardPointsPerUnit ?? this.rewardPointsPerUnit,
      inStock: inStock ?? this.inStock,
      isAvailable: isAvailable ?? this.isAvailable,
      isAsap60: isAsap60,
      selectedOptions: selectedOptions,
      previousUnitPrice: clearPreviousPrice
          ? null
          : (previousUnitPrice ?? this.previousUnitPrice),
      issueCode: clearIssue ? null : (issueCode ?? this.issueCode),
      issueMessage: clearIssue ? null : (issueMessage ?? this.issueMessage),
    );
  }
}

/// Multi-vendor cart grouping preserving vendor ownership for future split suborders.
class CartVendorGroup {
  final String vendorId;
  final String vendorName;
  final String vendorCity;
  final bool vendorVerified;
  final List<CartItemEntity> items;
  final double vendorSubtotal;
  final int totalQuantity;

  const CartVendorGroup({
    required this.vendorId,
    required this.vendorName,
    this.vendorCity = '',
    this.vendorVerified = true,
    required this.items,
    required this.vendorSubtotal,
    required this.totalQuantity,
  });
}

class CartSnapshot {
  final List<CartItemEntity> items;
  final List<CartItemEntity> unavailableItems;
  final List<CartValidationIssue> issues;
  final List<String> adjustments;
  final CartPriceSummary summary;
  final bool isGuest;

  const CartSnapshot({
    this.items = const [],
    this.unavailableItems = const [],
    this.issues = const [],
    this.adjustments = const [],
    this.summary = const CartPriceSummary(),
    this.isGuest = false,
  });

  List<CartItemEntity> get allDisplayItems => [...items, ...unavailableItems];

  int get totalQuantity =>
      items.fold<int>(0, (acc, item) => acc + item.quantity);

  bool get isEmpty => items.isEmpty && unavailableItems.isEmpty;

  bool get hasBlockingIssues =>
      unavailableItems.isNotEmpty || items.any((i) => !i.isCheckoutReady);

  List<CartVendorGroup> get vendorGroups {
    final grouped = <String, List<CartItemEntity>>{};
    for (final line in allDisplayItems) {
      final vId = line.vendorId.isNotEmpty ? line.vendorId : 'vnd-apex-01';
      grouped.putIfAbsent(vId, () => <CartItemEntity>[]).add(line);
    }

    return grouped.entries.map((entry) {
      final lines = entry.value;
      final first = lines.first;
      final subtotal = lines
          .where((l) => l.isAvailable && l.inStock)
          .fold<double>(0, (sum, l) => sum + l.totalPrice);
      final qty = lines
          .where((l) => l.isAvailable && l.inStock)
          .fold<int>(0, (sum, l) => sum + l.quantity);
      return CartVendorGroup(
        vendorId: entry.key,
        vendorName: first.vendorName.isNotEmpty
            ? first.vendorName
            : 'Buildora Verified Supplier',
        vendorCity: first.vendorCity,
        vendorVerified: first.vendorVerified,
        items: List<CartItemEntity>.unmodifiable(lines),
        vendorSubtotal: subtotal,
        totalQuantity: qty,
      );
    }).toList(growable: false);
  }
}
