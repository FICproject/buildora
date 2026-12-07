import '../../../addresses/data/models/address_models.dart';
import '../../domain/entities/checkout_entities.dart';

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

class CheckoutModels {
  CheckoutModels._();

  static CheckoutCoupon? tryParseCoupon(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final code = (raw['code'] ?? '').toString().trim();
    if (code.isEmpty) return null;
    return CheckoutCoupon(
      code: code,
      description: (raw['description'] ?? '').toString().trim(),
      discountType: (raw['discountType'] ?? 'FIXED').toString().trim(),
      discountValue: _toDouble(raw['discountValue']),
      minOrderValue: _toDouble(raw['minOrderValue']),
      maxDiscount:
          raw['maxDiscount'] != null ? _toDouble(raw['maxDiscount']) : null,
    );
  }

  static CheckoutLineItem parseLineItem(Map<String, dynamic> json) {
    return CheckoutLineItem(
      productId: (json['productId'] ?? '').toString().trim(),
      variantId: json['variantId']?.toString().trim(),
      sku: (json['sku'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      brand: (json['brand'] ?? '').toString().trim(),
      imageUrl: (json['image'] ?? json['imageUrl'] ?? '').toString().trim(),
      unit: (json['unit'] ?? 'unit').toString().trim(),
      quantity: _toInt(json['quantity'], fallback: 1),
      unitPrice: _toDouble(json['effectiveUnitPrice'] ?? json['unitPrice']),
      mrp: _toDouble(json['mrp']),
      gstRate: _toDouble(json['gstRate'], fallback: 18),
      gstAmount: _toDouble(json['gstAmount']),
      totalAmount: _toDouble(json['totalAmount'] ?? json['totalPrice']),
      vendorId: (json['vendorId'] ?? 'vnd-apex-01').toString().trim(),
      vendorName: (json['vendorName'] ?? 'Buildora Verified Supplier')
          .toString()
          .trim(),
      rewardPointsPerUnit: _toInt(
        json['rewardPointsPerUnit'] ?? json['rewardPoints'],
      ).clamp(0, 100000),
      totalEstimatedRewardPoints: _toInt(
        json['totalEstimatedRewardPoints'],
        fallback: _toInt(json['rewardPointsPerUnit'] ?? json['rewardPoints']) *
            _toInt(json['quantity'], fallback: 1),
      ).clamp(0, 100000000),
    );
  }

  static CheckoutValidationSnapshot fromValidateEnvelope(
    Map<String, dynamic> envelope,
    CheckoutDeliverySpeed speed,
  ) {
    final ok = envelope['success'] == true;
    if (!ok) {
      final rawErrors = envelope['errors'];
      final errs = rawErrors is List
          ? rawErrors
              .map((e) => e?.toString().trim() ?? '')
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
          : <String>[
              (envelope['message'] ?? 'Unable to validate checkout.').toString()
            ];
      return CheckoutValidationSnapshot(
        isValid: false,
        errors: errs,
        deliverySpeed: speed,
      );
    }

    final data = envelope['data'] is Map<String, dynamic>
        ? envelope['data'] as Map<String, dynamic>
        : envelope;

    final rawSummary = data['summary'] is Map<String, dynamic>
        ? data['summary'] as Map<String, dynamic>
        : <String, dynamic>{};

    final summary = CheckoutSummaryBreakdown(
      subtotal: _toDouble(rawSummary['subtotal']),
      itemDiscount: _toDouble(rawSummary['itemDiscount']),
      discountedSubtotal: _toDouble(rawSummary['discountedSubtotal']),
      couponDiscount: _toDouble(rawSummary['couponDiscount']),
      deliveryFee: _toDouble(rawSummary['deliveryFee']),
      handlingFee: _toDouble(rawSummary['handlingFee']),
      unloadingFee: _toDouble(rawSummary['unloadingFee']),
      gstTotal: _toDouble(rawSummary['gstTotal']),
      walletUsed: _toDouble(rawSummary['walletUsed']),
      grandTotal: _toDouble(rawSummary['grandTotal']),
      payableAmount: _toDouble(
        data['payableAmount'] ??
            rawSummary['payableAmount'] ??
            rawSummary['grandTotal'],
      ),
      itemCount: _toInt(rawSummary['itemCount']),
      estimatedRewardPoints: _toInt(
        data['estimatedRewardPoints'] ??
            data['totalEstimatedRewardPoints'] ??
            rawSummary['estimatedRewardPoints'],
      ).clamp(0, 100000000),
    );

    final validatedItems = <CheckoutLineItem>[];
    if (data['validatedItems'] is List) {
      for (final raw in data['validatedItems'] as List) {
        if (raw is Map<String, dynamic>) {
          validatedItems.add(parseLineItem(raw));
        }
      }
    }

    final vendorGroups = <CheckoutVendorGroup>[];
    if (data['vendorGroups'] is List) {
      for (final gRaw in data['vendorGroups'] as List) {
        if (gRaw is! Map<String, dynamic>) continue;
        final gItems = <CheckoutLineItem>[];
        if (gRaw['items'] is List) {
          for (final it in gRaw['items'] as List) {
            if (it is Map<String, dynamic>) gItems.add(parseLineItem(it));
          }
        }
        vendorGroups.add(
          CheckoutVendorGroup(
            vendorId: (gRaw['vendorId'] ?? 'vnd-apex-01').toString().trim(),
            vendorName: (gRaw['vendorName'] ?? 'Buildora Verified Supplier')
                .toString()
                .trim(),
            vendorCity: (gRaw['vendorCity'] ?? '').toString().trim(),
            vendorVerified: gRaw['vendorVerified'] as bool? ?? true,
            pickupWarehouseId:
                (gRaw['pickupWarehouseId'] ?? '').toString().trim(),
            pickupLocationLabel:
                (gRaw['pickupLocationLabel'] ?? '').toString().trim(),
            pickupCity: (gRaw['pickupCity'] ?? '').toString().trim(),
            vendorSubtotal: _toDouble(gRaw['vendorSubtotal']),
            itemCount: _toInt(gRaw['itemCount']),
            estimatedDeliveryTime:
                (gRaw['estimatedDeliveryTime'] ?? '').toString().trim(),
            items: gItems,
          ),
        );
      }
    }

    final svcMap = data['serviceability'] is Map<String, dynamic>
        ? data['serviceability'] as Map<String, dynamic>
        : null;
    final codMap = data['codConfig'] is Map<String, dynamic>
        ? data['codConfig'] as Map<String, dynamic>
        : null;
    final walletMap = data['walletConfig'] is Map<String, dynamic>
        ? data['walletConfig'] as Map<String, dynamic>
        : null;

    return CheckoutValidationSnapshot(
      isValid: true,
      summary: summary,
      vendorGroups: vendorGroups,
      validatedItems: validatedItems,
      serviceability:
          svcMap != null ? PincodeServiceabilityModel.fromJson(svcMap) : null,
      codConfig: codMap != null
          ? CheckoutCodConfig(
              codEnabled: codMap['codEnabled'] as bool? ?? true,
              codMaxOrderValue:
                  _toDouble(codMap['codMaxOrderValue'], fallback: 50000),
            )
          : const CheckoutCodConfig(),
      walletConfig: walletMap != null
          ? CheckoutWalletConfig(
              availableBalance: _toDouble(walletMap['availableBalance']),
              eligibleAmount: _toDouble(walletMap['eligibleAmount']),
              appliedAmount: _toDouble(walletMap['appliedAmount']),
              remainingPayable: _toDouble(walletMap['remainingPayable']),
              fullWalletCovered:
                  walletMap['fullWalletCovered'] as bool? ?? false,
              currency: (walletMap['currency'] ?? 'INR').toString().trim(),
            )
          : null,
      coupon: tryParseCoupon(data['coupon']),
      deliverySpeed: speed,
      payableAmount: summary.payableAmount,
      estimatedRewardPoints: summary.estimatedRewardPoints,
    );
  }

  static CheckoutSubmittedOrder parseOrder(
    Map<String, dynamic> json, {
    bool duplicatePrevented = false,
  }) {
    final itemsList = json['items'] is List ? json['items'] as List : const [];
    final vendorIds = <String>{};
    for (final it in itemsList) {
      if (it is Map && it['vendorId'] != null) {
        vendorIds.add(it['vendorId'].toString());
      }
    }
    return CheckoutSubmittedOrder(
      id: (json['id'] ?? '').toString().trim(),
      orderNumber: (json['orderNumber'] ?? '').toString().trim(),
      status: (json['status'] ?? 'ORDER_PLACED').toString().trim(),
      paymentMethod: (json['paymentMethod'] ?? 'COD').toString().trim(),
      paymentStatus: (json['paymentStatus'] ?? 'PENDING').toString().trim(),
      payableAmount: _toDouble(json['payableAmount'] ?? json['grandTotal']),
      estimatedDeliveryTime:
          (json['estimatedDeliveryTime'] ?? '').toString().trim(),
      vendorGroupCount: vendorIds.isEmpty ? 1 : vendorIds.length,
      duplicatePrevented: duplicatePrevented,
    );
  }
}
