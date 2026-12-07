import '../../domain/entities/cart_entities.dart';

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

CartValidationIssueCode parseCartIssueCode(dynamic raw) {
  switch ((raw ?? '').toString().trim().toUpperCase()) {
    case 'PRODUCT_UNAVAILABLE':
    case 'PRODUCT_NOT_FOUND':
      return CartValidationIssueCode.productUnavailable;
    case 'OUT_OF_STOCK':
    case 'VARIANT_OUT_OF_STOCK':
      return CartValidationIssueCode.outOfStock;
    case 'VARIANT_UNAVAILABLE':
    case 'VARIANT_NOT_FOUND':
      return CartValidationIssueCode.variantUnavailable;
    case 'INSUFFICIENT_STOCK':
      return CartValidationIssueCode.insufficientStock;
    case 'MIN_QUANTITY_ADJUSTED':
    case 'MIN_QUANTITY_REQUIRED':
      return CartValidationIssueCode.minQuantityAdjusted;
    case 'PRICE_CHANGED':
      return CartValidationIssueCode.priceChanged;
    case 'VENDOR_UNAVAILABLE':
      return CartValidationIssueCode.vendorUnavailable;
    default:
      return CartValidationIssueCode.unknown;
  }
}

class CartValidationIssueModel {
  CartValidationIssueModel._();

  static CartValidationIssue fromJson(Map<String, dynamic> json) {
    return CartValidationIssue(
      productId: (json['productId'] ?? '').toString().trim(),
      variantId: json['variantId']?.toString().trim().isNotEmpty == true
          ? json['variantId'].toString().trim()
          : null,
      code: parseCartIssueCode(json['code']),
      message: (json['message'] ?? '').toString().trim(),
      previousPrice: json['previousPrice'] != null
          ? _toDouble(json['previousPrice'])
          : null,
      currentPrice:
          json['currentPrice'] != null ? _toDouble(json['currentPrice']) : null,
      availableStock: json['availableStock'] != null
          ? _toInt(json['availableStock'])
          : null,
    );
  }
}

class CartSummaryModel {
  CartSummaryModel._();

  static CartPriceSummary fromJson(
    Map<String, dynamic>? json, {
    List<CartItemEntity> fallbackItems = const [],
  }) {
    if (json == null) {
      return computeFallbackSummary(fallbackItems);
    }

    final breakdown = <CartHandlingBreakdownItem>[];
    if (json['handlingBreakdown'] is List) {
      for (final raw in json['handlingBreakdown'] as List) {
        if (raw is! Map<String, dynamic>) continue;
        breakdown.add(
          CartHandlingBreakdownItem(
            type: (raw['type'] ?? '').toString().trim(),
            title: (raw['title'] ?? '').toString().trim(),
            amount: _toDouble(raw['amount']),
            explanation: (raw['explanation'] ?? '').toString().trim(),
          ),
        );
      }
    }

    final discountedSubtotal = _toDouble(
      json['discountedSubtotal'] ?? json['estimatedTotal'] ?? json['subtotal'],
    );
    final rawDelivery = json['deliveryFee'];
    final deliveryStatus =
        (json['deliveryFeeStatus'] ?? 'CALCULATED_AT_CHECKOUT').toString();

    return CartPriceSummary(
      subtotal: _toDouble(json['subtotal'], fallback: discountedSubtotal),
      itemDiscount: _toDouble(json['itemDiscount']),
      discountedSubtotal: discountedSubtotal,
      mrpTotal: _toDouble(json['mrpTotal'], fallback: discountedSubtotal),
      mrpSavings: _toDouble(json['mrpSavings']),
      couponDiscount: _toDouble(json['couponDiscount']),
      deliveryFee: rawDelivery is num ? rawDelivery.toDouble() : null,
      handlingFee: _toDouble(json['handlingFee']),
      handlingBreakdown: breakdown,
      gstTotal: _toDouble(json['gstTotal']),
      estimatedTotal: _toDouble(
        json['estimatedTotal'],
        fallback: discountedSubtotal,
      ),
      freeDeliveryThreshold: json['freeDeliveryThreshold'] is num
          ? (json['freeDeliveryThreshold'] as num).toDouble()
          : null,
      itemCount: _toInt(
        json['itemCount'],
        fallback: fallbackItems.fold<int>(0, (s, i) => s + i.quantity),
      ),
      estimatedRewardPoints: _toInt(
        json['estimatedRewardPoints'],
        fallback: fallbackItems.fold<int>(
          0,
          (s, i) => s + i.totalEstimatedRewardPoints,
        ),
      ),
      deliveryFeeStatus: deliveryStatus,
    );
  }

  /// Conservative fallback when offline or before `/cart/calculate` responds;
  /// never assumes delivery is free and marks delivery as calculated at checkout.
  static CartPriceSummary computeFallbackSummary(List<CartItemEntity> items) {
    final active = items.where((i) => i.isAvailable && i.inStock).toList();
    double rawSubtotal = 0;
    double mrpTotal = 0;
    double effectiveSubtotal = 0;
    double gstTotal = 0;
    int itemCount = 0;
    int estimatedRewardPoints = 0;

    for (final item in active) {
      rawSubtotal += item.price * item.quantity;
      final effTotal = item.effectiveUnitPrice * item.quantity;
      effectiveSubtotal += effTotal;
      final unitMrp = item.mrp > item.effectiveUnitPrice
          ? item.mrp
          : item.effectiveUnitPrice;
      mrpTotal += unitMrp * item.quantity;
      final rate = item.gstRate;
      if (rate > 0) {
        gstTotal += effTotal * (rate / (100 + rate));
      }
      itemCount += item.quantity;
      estimatedRewardPoints += item.totalEstimatedRewardPoints;
    }

    final itemDiscount =
        (rawSubtotal - effectiveSubtotal).clamp(0, double.infinity).toDouble();
    final mrpSavings =
        (mrpTotal - effectiveSubtotal).clamp(0, double.infinity).toDouble();

    return CartPriceSummary(
      subtotal: rawSubtotal.roundToDouble(),
      itemDiscount: itemDiscount.roundToDouble(),
      discountedSubtotal: effectiveSubtotal.roundToDouble(),
      mrpTotal: mrpTotal.roundToDouble(),
      mrpSavings: mrpSavings.roundToDouble(),
      deliveryFee: null,
      gstTotal: gstTotal.roundToDouble(),
      estimatedTotal: effectiveSubtotal.roundToDouble(),
      itemCount: itemCount,
      estimatedRewardPoints: estimatedRewardPoints,
      deliveryFeeStatus: 'CALCULATED_AT_CHECKOUT',
    );
  }
}

class CartItemModel {
  CartItemModel._();

  static CartItemEntity? tryFromJson(
    Map<String, dynamic> json, {
    bool forceAvailable = true,
  }) {
    final productId = (json['productId'] ?? json['id'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    if (productId.isEmpty || name.isEmpty) return null;

    final rawOptions = json['selectedOptions'];
    final options = <String, String>{};
    if (rawOptions is Map) {
      rawOptions.forEach((k, v) {
        final key = k.toString().trim();
        final val = v?.toString().trim() ?? '';
        if (key.isNotEmpty && val.isNotEmpty) {
          options[key] = val;
        }
      });
    }

    final effUnit = _toDouble(
      json['effectiveUnitPrice'] ??
          json['currentPrice'] ??
          json['unitPrice'] ??
          json['price'],
    );
    final basePrice = _toDouble(json['price'], fallback: effUnit);
    final mrp = _toDouble(json['mrp'], fallback: effUnit);
    final qty = _toInt(json['quantity'], fallback: 1).clamp(1, 99999);
    final total = _toDouble(json['totalPrice'], fallback: effUnit * qty);
    final maxStock = _toInt(
      json['maxStock'] ?? json['availableStock'],
      fallback: 0,
    ).clamp(0, 999999);
    final moq = _toInt(json['moq'], fallback: 1).clamp(1, 9999);
    final maxOrderRaw = _toInt(json['maxOrderQuantity'], fallback: 0);
    final variantRaw = json['variantId']?.toString().trim();
    final variantId =
        variantRaw != null && variantRaw.isNotEmpty ? variantRaw : null;

    final isAvailable =
        forceAvailable && (json['isAvailable'] as bool? ?? true);
    final inStock =
        (json['inStock'] as bool? ?? (maxStock > 0)) && maxStock > 0;

    return CartItemEntity(
      productId: productId,
      variantId: variantId,
      variantName: json['variantName']?.toString().trim(),
      sku: (json['sku'] ?? '').toString().trim(),
      name: name,
      slug: (json['slug'] ?? productId).toString().trim(),
      brand: (json['brand'] ?? '').toString().trim(),
      vendorId: (json['vendorId'] ?? 'vnd-apex-01').toString().trim(),
      vendorName: (json['vendorName'] ?? 'Buildora Verified Supplier')
          .toString()
          .trim(),
      vendorCity: (json['vendorCity'] ?? '').toString().trim(),
      vendorVerified: json['vendorVerified'] as bool? ?? true,
      imageUrl: (json['image'] ?? json['imageUrl'] ?? '').toString().trim(),
      unit: (json['unit'] ?? 'unit').toString().trim(),
      price: basePrice,
      effectiveUnitPrice: effUnit,
      mrp: mrp,
      gstRate: _toDouble(json['gstRate'], fallback: 18),
      quantity: qty,
      moq: moq,
      maxOrderQuantity: maxOrderRaw > 0 ? maxOrderRaw : null,
      maxStock: maxStock,
      bulkDiscountPercentage: _toDouble(json['bulkDiscountPercentage']),
      totalPrice: total,
      rewardPointsPerUnit: _toInt(
        json['rewardPointsPerUnit'] ?? json['rewardPoints'],
      ).clamp(0, 100000),
      inStock: inStock,
      isAvailable: isAvailable,
      isAsap60: json['isAsap60'] as bool? ?? false,
      selectedOptions: options,
      previousUnitPrice: json['previousUnitPrice'] != null
          ? _toDouble(json['previousUnitPrice'])
          : null,
      issueCode: json['issueCode'] != null
          ? parseCartIssueCode(json['issueCode'])
          : null,
      issueMessage: json['issueMessage']?.toString().trim(),
    );
  }

  /// Stores only minimal non-sensitive guest cart line fields in SharedPreferences.
  static Map<String, dynamic> toGuestCacheJson(CartItemEntity item) {
    return <String, dynamic>{
      'productId': item.productId,
      if (item.variantId != null) 'variantId': item.variantId,
      if (item.variantName != null) 'variantName': item.variantName,
      'name': item.name,
      'slug': item.slug,
      'brand': item.brand,
      'vendorId': item.vendorId,
      'vendorName': item.vendorName,
      'image': item.imageUrl,
      'unit': item.unit,
      'price': item.price,
      'effectiveUnitPrice': item.effectiveUnitPrice,
      'mrp': item.mrp,
      'gstRate': item.gstRate,
      'quantity': item.quantity,
      'moq': item.moq,
      'rewardPointsPerUnit': item.rewardPointsPerUnit,
      if (item.maxOrderQuantity != null)
        'maxOrderQuantity': item.maxOrderQuantity,
      'maxStock': item.maxStock,
      'isAsap60': item.isAsap60,
      if (item.selectedOptions.isNotEmpty)
        'selectedOptions': item.selectedOptions,
    };
  }
}

class CartSnapshotModel {
  CartSnapshotModel._();

  static CartSnapshot fromServerPayload(
    Map<String, dynamic> data, {
    bool isGuest = false,
  }) {
    final issues = <CartValidationIssue>[];
    if (data['issues'] is List) {
      for (final raw in data['issues'] as List) {
        if (raw is Map<String, dynamic>) {
          issues.add(CartValidationIssueModel.fromJson(raw));
        }
      }
    }

    final issueByLine = <String, CartValidationIssue>{};
    for (final issue in issues) {
      issueByLine[issue.lineKey] = issue;
    }

    final items = <CartItemEntity>[];
    if (data['items'] is List) {
      for (final raw in data['items'] as List) {
        if (raw is! Map<String, dynamic>) continue;
        final parsed = CartItemModel.tryFromJson(raw);
        if (parsed == null) continue;
        final lineIssue = issueByLine[parsed.lineKey];
        items.add(
          lineIssue != null
              ? parsed.copyWith(
                  previousUnitPrice:
                      lineIssue.code == CartValidationIssueCode.priceChanged
                          ? lineIssue.previousPrice
                          : parsed.previousUnitPrice,
                  issueCode: lineIssue.code,
                  issueMessage: lineIssue.message,
                )
              : parsed,
        );
      }
    }

    final unavailableItems = <CartItemEntity>[];
    if (data['unavailableItems'] is List) {
      for (final raw in data['unavailableItems'] as List) {
        if (raw is! Map<String, dynamic>) continue;
        final parsed = CartItemModel.tryFromJson(raw, forceAvailable: false);
        if (parsed != null) unavailableItems.add(parsed);
      }
    }

    final adjustments = <String>[];
    if (data['adjustments'] is List) {
      for (final a in data['adjustments'] as List) {
        final str = a?.toString().trim() ?? '';
        if (str.isNotEmpty) adjustments.add(str);
      }
    }

    final rawSummary = data['summary'] is Map<String, dynamic>
        ? data['summary'] as Map<String, dynamic>
        : null;
    final summary = CartSummaryModel.fromJson(rawSummary, fallbackItems: items);

    return CartSnapshot(
      items: items,
      unavailableItems: unavailableItems,
      issues: issues,
      adjustments: adjustments,
      summary: summary,
      isGuest: isGuest,
    );
  }
}
