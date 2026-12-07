import '../../../addresses/data/models/address_models.dart';
import '../../../addresses/domain/entities/address_entities.dart';
import '../../domain/entities/order_entities.dart';

double _toDouble(dynamic raw, {double fallback = 0}) {
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

int _toInt(dynamic raw, {int fallback = 0}) {
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

GeoCoordinatePoint? _parseCoord(dynamic raw) {
  if (raw is! Map) return null;
  final lat = _toDouble(raw['latitude'] ?? raw['lat'], fallback: double.nan);
  final lng = _toDouble(raw['longitude'] ?? raw['lng'], fallback: double.nan);
  final pt = GeoCoordinatePoint(latitude: lat, longitude: lng);
  return pt.isValid ? pt : null;
}

CustomerAddress? _parseAddressSnapshot(dynamic raw) {
  if (raw is! Map) return null;
  final map = raw.map((k, v) => MapEntry(k.toString(), v));
  if ((map['id'] ?? '').toString().trim().isEmpty) {
    map['id'] = 'addr-snapshot';
  }
  return CustomerAddressModel.tryFromJson(map);
}

class OrderModels {
  OrderModels._();

  static OrderItemSnapshot parseItem(Map<String, dynamic> json) {
    final qty = _toInt(json['quantity'], fallback: 1);
    final unitPrice = _toDouble(
      json['effectiveUnitPrice'] ?? json['unitPrice'] ?? json['price'],
    );
    final total = _toDouble(
      json['totalAmount'] ?? json['totalPrice'],
      fallback: unitPrice * qty,
    );
    return OrderItemSnapshot(
      productId: (json['productId'] ?? json['id'] ?? '').toString().trim(),
      variantId: json['variantId']?.toString().trim(),
      sku: (json['sku'] ?? '').toString().trim(),
      variantLabel:
          (json['variantName'] ?? json['variantLabel'] ?? '').toString().trim(),
      name: (json['name'] ?? 'Material Item').toString().trim(),
      brand: (json['brand'] ?? '').toString().trim(),
      imageUrl: (json['image'] ?? json['imageUrl'] ?? '').toString().trim(),
      unit: (json['unit'] ?? 'unit').toString().trim(),
      quantity: qty,
      unitPrice: unitPrice,
      mrp: _toDouble(json['mrp'], fallback: unitPrice),
      gstRate: _toDouble(json['gstRate'], fallback: 18),
      gstAmount: _toDouble(json['gstAmount']),
      totalAmount: total,
      vendorId: (json['vendorId'] ?? '').toString().trim(),
      vendorName: (json['vendorName'] ?? 'Verified Supplier').toString().trim(),
      shortageQuantity: _toInt(json['shortageQuantity']),
      rewardPointsPerUnit: _toInt(
        json['rewardPointsPerUnit'] ?? json['rewardPoints'],
      ),
      totalEstimatedRewardPoints: _toInt(
        json['totalEstimatedRewardPoints'] ?? json['actualEligibleRewardPoints'],
        fallback: _toInt(json['rewardPointsPerUnit'] ?? json['rewardPoints']) * qty,
      ),
    );
  }

  static OrderTimelineEntry parseTimelineEntry(Map<String, dynamic> json) {
    return OrderTimelineEntry(
      status: (json['status'] ?? 'ORDER_PLACED').toString().trim(),
      title: (json['title'] ?? json['status'] ?? '').toString().trim(),
      description:
          (json['description'] ?? json['remarks'] ?? '').toString().trim(),
      timestamp: (json['timestamp'] ?? '').toString().trim(),
      completed: json['completed'] as bool? ?? true,
    );
  }

  static OrderDeliveryPartnerInfo? parsePartner(dynamic raw) {
    if (raw is! Map) return null;
    final json = raw.map((k, v) => MapEntry(k.toString(), v));
    final firstName =
        (json['firstName'] ?? json['name'] ?? '').toString().trim();
    if (firstName.isEmpty && (json['vehicleNumber'] ?? '').toString().isEmpty) {
      return null;
    }
    return OrderDeliveryPartnerInfo(
      name: (json['name'] ?? firstName).toString().trim(),
      firstName: firstName.isNotEmpty ? firstName.split(' ').first : 'Partner',
      partnerName: json['partnerName']?.toString().trim(),
      vehicleType: json['vehicleType']?.toString().trim(),
      vehicleNumber: json['vehicleNumber']?.toString().trim(),
      dispatchHub: json['dispatchHub']?.toString().trim(),
      maskedPhone:
          (json['maskedPhone'] ?? json['maskedDriverPhone'])?.toString().trim(),
      contactAvailable: json['contactAvailable'] as bool? ??
          (json['maskedPhone'] ?? '').toString().isNotEmpty,
      status: (json['status'] ?? '').toString().trim(),
    );
  }

  static OrderShipmentSnapshot parseShipment(Map<String, dynamic> json) {
    final events = <OrderTimelineEntry>[];
    if (json['trackingEvents'] is List) {
      for (final e in json['trackingEvents'] as List) {
        if (e is Map<String, dynamic>) {
          events.add(parseTimelineEntry(e));
        } else if (e is Map) {
          events.add(
              parseTimelineEntry(e.map((k, v) => MapEntry(k.toString(), v))));
        }
      }
    }
    final otpRaw = json['deliveryOtp']?.toString().trim();
    return OrderShipmentSnapshot(
      id: (json['id'] ?? '').toString().trim(),
      orderNumber: (json['orderNumber'] ?? '').toString().trim(),
      vendorOrderId: json['vendorOrderId']?.toString().trim(),
      vendorId: json['vendorId']?.toString().trim(),
      status: (json['status'] ?? 'CREATED').toString().trim(),
      partnerName: json['partnerName']?.toString().trim(),
      driverFirstName:
          (json['driverFirstName'] ?? json['driverName'])?.toString().trim(),
      maskedDriverPhone: json['maskedDriverPhone']?.toString().trim(),
      vehicleType: json['vehicleType']?.toString().trim(),
      vehicleNumber: json['vehicleNumber']?.toString().trim(),
      dispatchHub: json['dispatchHub']?.toString().trim(),
      pickupWarehouseName: json['pickupWarehouseName']?.toString().trim(),
      pickupAddress: json['pickupAddress']?.toString().trim(),
      pickupCoordinates: _parseCoord(json['pickupCoordinates']),
      liveCoordinates: _parseCoord(json['liveCoordinates']),
      lastKnownLocation: json['lastKnownLocation']?.toString().trim(),
      lastLocationUpdatedAt: json['lastLocationUpdatedAt']?.toString().trim(),
      isLiveLocationStale: json['isLiveLocationStale'] as bool? ?? true,
      estimatedArrivalTime: json['estimatedArrivalTime']?.toString().trim(),
      totalWeightKg: json['totalWeightKg'] != null
          ? _toDouble(json['totalWeightKg'])
          : null,
      packageCount:
          json['packageCount'] != null ? _toInt(json['packageCount']) : null,
      deliveryOtp: (otpRaw != null && otpRaw.isNotEmpty) ? otpRaw : null,
      otpAvailable: json['otpAvailable'] as bool? ??
          (otpRaw != null && otpRaw.isNotEmpty),
      deliveredAt: json['deliveredAt']?.toString().trim(),
      recipientName: json['recipientName']?.toString().trim(),
      proofOfDeliveryUrl: json['proofOfDeliveryUrl']?.toString().trim(),
      delayReason: json['delayReason']?.toString().trim(),
      trackingEvents: events,
    );
  }

  static OrderInvoiceInfo parseInvoice(Map<String, dynamic> json) {
    final sup = json['supplierDetails'] is Map
        ? json['supplierDetails'] as Map
        : const <String, dynamic>{};
    return OrderInvoiceInfo(
      id: (json['id'] ?? json['invoiceNumber'] ?? '').toString().trim(),
      invoiceNumber:
          (json['invoiceNumber'] ?? json['id'] ?? '').toString().trim(),
      vendorId: (json['vendorId'] ?? '').toString().trim(),
      vendorName:
          (json['vendorName'] ?? sup['tradeName'] ?? '').toString().trim(),
      legalBusinessName: sup['legalBusinessName']?.toString().trim(),
      gstin: sup['gstin']?.toString().trim(),
      totalAmount: _toDouble(json['totalAmount'] ?? json['grandTotal']),
      issuedAt: (json['issuedAt'] ?? json['createdAt'] ?? '').toString().trim(),
      isCreditNote: json['isCreditNote'] as bool? ?? false,
    );
  }

  static VendorFulfilmentSplit parseVendorSplit(Map<String, dynamic> json) {
    final items = <OrderItemSnapshot>[];
    if (json['items'] is List) {
      for (final raw in json['items'] as List) {
        if (raw is Map<String, dynamic>) {
          items.add(parseItem(raw));
        } else if (raw is Map) {
          items.add(parseItem(raw.map((k, v) => MapEntry(k.toString(), v))));
        }
      }
    }
    final timeline = <OrderTimelineEntry>[];
    if (json['timeline'] is List) {
      for (final raw in json['timeline'] as List) {
        if (raw is Map<String, dynamic>) {
          timeline.add(parseTimelineEntry(raw));
        } else if (raw is Map) {
          timeline.add(
            parseTimelineEntry(raw.map((k, v) => MapEntry(k.toString(), v))),
          );
        }
      }
    }

    final shipment = json['shipment'] is Map
        ? parseShipment(
            (json['shipment'] as Map).map((k, v) => MapEntry(k.toString(), v)),
          )
        : null;
    final invoice = json['invoice'] is Map
        ? parseInvoice(
            (json['invoice'] as Map).map((k, v) => MapEntry(k.toString(), v)),
          )
        : null;
    final addrSnap = json['pickupAddressSnapshot'] is Map
        ? (json['pickupAddressSnapshot'] as Map)
            .values
            .where((v) => v != null && v.toString().trim().isNotEmpty)
            .join(', ')
        : null;

    return VendorFulfilmentSplit(
      vendorOrderId:
          (json['vendorOrderId'] ?? json['id'] ?? '').toString().trim(),
      vendorId: (json['vendorId'] ?? '').toString().trim(),
      vendorName: (json['vendorName'] ?? 'Verified Supplier').toString().trim(),
      vendorCity: (json['vendorCity'] ?? 'Bengaluru').toString().trim(),
      pickupWarehouseName: json['pickupWarehouseName']?.toString().trim(),
      pickupAddressText: addrSnap,
      pickupCoordinates: _parseCoord(json['pickupCoordinates']),
      status: (json['status'] ?? 'ORDER_PLACED').toString().trim(),
      items: items,
      timeline: timeline,
      hasShortage: json['hasShortage'] as bool? ?? false,
      shipment: shipment,
      invoice: invoice,
      rewardSummary: json['rewardSummary'] != null
          ? parseRewardSummary(
              json['rewardSummary'],
              fallbackItems: items,
              orderStatus: (json['status'] ?? 'ORDER_PLACED').toString().trim(),
            )
          : null,
      updatedAt: json['updatedAt']?.toString().trim(),
    );
  }

  static OrderRewardSummary parseRewardSummary(
    dynamic raw, {
    List<OrderItemSnapshot> fallbackItems = const [],
    String orderStatus = '',
    String paymentStatus = '',
    int fallbackEstimatedPoints = 0,
    int fallbackCreditedPoints = 0,
    String fallbackRewardStatus = '',
    String? cancellationReason,
  }) {
    if (raw is Map) {
      final json = raw.map((k, v) => MapEntry(k.toString(), v));
      final parsedItems = <OrderRewardItemBreakdown>[];
      if (json['items'] is List) {
        for (final entry in json['items'] as List) {
          if (entry is Map) {
            final m = entry.map((k, v) => MapEntry(k.toString(), v));
            final qty = _toInt(m['quantity'], fallback: 1);
            final perUnit = _toInt(m['rewardPointsPerUnit']);
            final tot = _toInt(m['totalPoints'], fallback: perUnit * qty);
            if (tot > 0 || perUnit > 0) {
              parsedItems.add(
                OrderRewardItemBreakdown(
                  productId: (m['productId'] ?? '').toString().trim(),
                  productName:
                      (m['productName'] ?? 'Construction Material').toString(),
                  quantity: qty,
                  rewardPointsPerUnit: perUnit,
                  totalPoints: tot,
                ),
              );
            }
          }
        }
      }
      final totalPts = _toInt(json['totalRewardPoints']);
      return OrderRewardSummary(
        hasRewards: json['hasRewards'] == true || totalPts > 0,
        status: (json['status'] ?? 'NONE').toString().trim(),
        statusLabel: (json['statusLabel'] ?? 'Pending').toString().trim(),
        statusMessage: (json['statusMessage'] ?? '').toString().trim(),
        totalRewardPoints: totalPts,
        creditedRewardPoints: _toInt(json['creditedRewardPoints']),
        pendingRewardPoints: _toInt(json['pendingRewardPoints']),
        blockedRewardPoints: _toInt(json['blockedRewardPoints']),
        pointValueInr: _toDouble(json['pointValueInr'], fallback: 1),
        walletCreditAmountInr: _toDouble(json['walletCreditAmountInr']),
        reason: json['reason']?.toString().trim(),
        items: parsedItems,
      );
    }

    final breakdown = <OrderRewardItemBreakdown>[];
    for (final it in fallbackItems) {
      final tot = it.totalEstimatedRewardPoints > 0
          ? it.totalEstimatedRewardPoints
          : it.rewardPointsPerUnit * it.quantity;
      if (tot > 0 || it.rewardPointsPerUnit > 0) {
        final perUnit = it.rewardPointsPerUnit > 0
            ? it.rewardPointsPerUnit
            : (it.quantity > 0 ? tot ~/ it.quantity : 0);
        breakdown.add(
          OrderRewardItemBreakdown(
            productId: it.productId,
            productName: it.name,
            quantity: it.quantity,
            rewardPointsPerUnit: perUnit,
            totalPoints: perUnit > 0 ? perUnit * it.quantity : tot,
          ),
        );
      }
    }
    final totalFromItems = breakdown.fold<int>(0, (s, i) => s + i.totalPoints);
    final totalPts =
        totalFromItems > 0 ? totalFromItems : fallbackEstimatedPoints;
    if (totalPts <= 0) {
      return const OrderRewardSummary();
    }

    final st = orderStatus.toUpperCase();
    final pay = paymentStatus.toUpperCase();
    final rewSt = fallbackRewardStatus.toUpperCase();
    if (st == 'CANCELLED' ||
        st == 'REJECTED' ||
        st == 'RETURNED' ||
        st == 'REFUNDED' ||
        pay == 'FAILED' ||
        rewSt == 'REVERSED') {
      return OrderRewardSummary(
        hasRewards: true,
        status: 'CANCELLED_NOT_ELIGIBLE',
        statusLabel: 'Cancelled / Not Eligible',
        statusMessage: cancellationReason?.isNotEmpty == true
            ? cancellationReason!
            : 'Order was cancelled, returned, or ineligible for reward credit.',
        totalRewardPoints: totalPts,
        items: breakdown,
      );
    }
    if (fallbackCreditedPoints > 0 || rewSt == 'CREDITED') {
      return OrderRewardSummary(
        hasRewards: true,
        status: rewSt == 'PARTIAL' ? 'PARTIAL' : 'CREDITED',
        statusLabel: rewSt == 'PARTIAL' ? 'Partially Credited' : 'Credited',
        statusMessage: rewSt == 'PARTIAL'
            ? 'Credited for verified delivered items; remaining supplier items await delivery or 3-day verification.'
            : 'Your reward points have been credited to your Buildora Wallet.',
        totalRewardPoints: totalPts,
        creditedRewardPoints:
            fallbackCreditedPoints > 0 ? fallbackCreditedPoints : totalPts,
        walletCreditAmountInr:
            (fallbackCreditedPoints > 0 ? fallbackCreditedPoints : totalPts)
                .toDouble(),
        items: breakdown,
      );
    }
    if (st == 'DELIVERED' ||
        st == 'COMPLETED' ||
        st == 'PARTIALLY_DELIVERED' ||
        rewSt == 'PENDING_WAITING_PERIOD') {
      return OrderRewardSummary(
        hasRewards: true,
        status: 'DELIVERED_VERIFICATION_PENDING',
        statusLabel: 'Delivered – Verification Pending',
        statusMessage:
            'Your reward points will be credited after the 3-day verification period.',
        totalRewardPoints: totalPts,
        pendingRewardPoints: totalPts,
        walletCreditAmountInr: totalPts.toDouble(),
        items: breakdown,
      );
    }
    return OrderRewardSummary(
      hasRewards: true,
      status: 'PENDING',
      statusLabel: 'Pending',
      statusMessage: 'Reward points will be credited after successful delivery.',
      totalRewardPoints: totalPts,
      pendingRewardPoints: totalPts,
      walletCreditAmountInr: totalPts.toDouble(),
      items: breakdown,
    );
  }

  static OrderRefundSummary parseRefundSummary(dynamic raw) {
    if (raw is! Map) return const OrderRefundSummary();
    final json = raw.map((k, v) => MapEntry(k.toString(), v));
    return OrderRefundSummary(
      hasRefund: json['hasRefund'] as bool? ?? false,
      refundStatus: json['refundStatus']?.toString().trim(),
      refundReason: json['refundReason']?.toString().trim(),
      refundDestination: json['refundDestination']?.toString().trim(),
      walletRefundAmount: _toDouble(json['walletRefundAmount']),
      gatewayRefundAmount: _toDouble(json['gatewayRefundAmount']),
      razorpayRefundId: json['razorpayRefundId']?.toString().trim(),
      refundUpdatedAt: json['refundUpdatedAt']?.toString().trim(),
    );
  }

  static CustomerOrderEntity parseOrder(Map<String, dynamic> json) {
    final items = <OrderItemSnapshot>[];
    if (json['items'] is List) {
      for (final raw in json['items'] as List) {
        if (raw is Map<String, dynamic>) {
          items.add(parseItem(raw));
        } else if (raw is Map) {
          items.add(parseItem(raw.map((k, v) => MapEntry(k.toString(), v))));
        }
      }
    }

    final timeline = <OrderTimelineEntry>[];
    if (json['timeline'] is List) {
      for (final raw in json['timeline'] as List) {
        if (raw is Map<String, dynamic>) {
          timeline.add(parseTimelineEntry(raw));
        } else if (raw is Map) {
          timeline.add(
            parseTimelineEntry(raw.map((k, v) => MapEntry(k.toString(), v))),
          );
        }
      }
    }

    final shipments = <OrderShipmentSnapshot>[];
    if (json['shipments'] is List) {
      for (final raw in json['shipments'] as List) {
        if (raw is Map<String, dynamic>) {
          shipments.add(parseShipment(raw));
        } else if (raw is Map) {
          shipments.add(
            parseShipment(raw.map((k, v) => MapEntry(k.toString(), v))),
          );
        }
      }
    }

    final splits = <VendorFulfilmentSplit>[];
    if (json['vendorSplits'] is List) {
      for (final raw in json['vendorSplits'] as List) {
        if (raw is Map<String, dynamic>) {
          splits.add(parseVendorSplit(raw));
        } else if (raw is Map) {
          splits.add(
            parseVendorSplit(raw.map((k, v) => MapEntry(k.toString(), v))),
          );
        }
      }
    }

    final invoices = <OrderInvoiceInfo>[];
    if (json['invoices'] is List) {
      for (final raw in json['invoices'] as List) {
        if (raw is Map<String, dynamic>) {
          invoices.add(parseInvoice(raw));
        } else if (raw is Map) {
          invoices.add(
            parseInvoice(raw.map((k, v) => MapEntry(k.toString(), v))),
          );
        }
      }
    }

    final returns = <OrderReturnRecord>[];
    if (json['returns'] is List) {
      for (final raw in json['returns'] as List) {
        if (raw is Map) {
          final m = raw.map((k, v) => MapEntry(k.toString(), v));
          returns.add(
            OrderReturnRecord(
              id: (m['id'] ?? '').toString().trim(),
              vendorId: (m['vendorId'] ?? '').toString().trim(),
              status: (m['status'] ?? 'REQUESTED').toString().trim(),
              totalRefundAmount: _toDouble(m['totalRefundAmount']),
              requestedAt: (m['requestedAt'] ?? '').toString().trim(),
              comments: m['comments']?.toString().trim(),
            ),
          );
        }
      }
    }

    final grand = _toDouble(json['grandTotal'] ?? json['totalAmount']);
    final payable = _toDouble(json['payableAmount'], fallback: grand);

    return CustomerOrderEntity(
      id: (json['id'] ?? '').toString().trim(),
      orderNumber: (json['orderNumber'] ?? json['id'] ?? '').toString().trim(),
      status: (json['status'] ?? 'ORDER_PLACED').toString().trim(),
      paymentStatus: (json['paymentStatus'] ?? 'PENDING').toString().trim(),
      paymentMethod: (json['paymentMethod'] ?? 'COD').toString().trim(),
      createdAt: (json['createdAt'] ?? '').toString().trim(),
      updatedAt:
          (json['updatedAt'] ?? json['createdAt'] ?? '').toString().trim(),
      estimatedDeliveryTime: json['estimatedDeliveryTime']?.toString().trim(),
      deliveredAt: json['deliveredAt']?.toString().trim(),
      deliveryOption:
          (json['deliveryOption'] ?? json['deliverySpeed'] ?? 'ASAP_60')
              .toString()
              .trim(),
      deliveryAddress: _parseAddressSnapshot(json['deliveryAddress']),
      destinationCoordinates: _parseCoord(json['destinationCoordinates']),
      subtotal: _toDouble(json['subtotal']),
      itemDiscount: _toDouble(json['itemDiscount']),
      couponDiscount: _toDouble(json['couponDiscount']),
      couponCode: json['couponCode']?.toString().trim(),
      walletUsed: _toDouble(json['walletUsed']),
      deliveryFee: _toDouble(json['deliveryFee']),
      handlingFee: _toDouble(json['handlingFee']),
      unloadingFee: _toDouble(json['unloadingFee']),
      gstTotal: _toDouble(json['gstTotal']),
      grandTotal: grand,
      payableAmount: payable,
      isBusinessOrder: json['isBusinessOrder'] as bool? ?? false,
      gstin: json['gstin']?.toString().trim(),
      companyName: json['companyName']?.toString().trim(),
      razorpayPaymentId: json['razorpayPaymentId']?.toString().trim(),
      canCancel: json['canCancel'] as bool? ?? false,
      canRetryPayment: json['canRetryPayment'] as bool? ?? false,
      cancellationReason: json['cancellationReason']?.toString().trim(),
      cancelledAt: json['cancelledAt']?.toString().trim(),
      issueReported: json['issueReported'] is Map
          ? (json['issueReported'] as Map)
              .map((k, v) => MapEntry(k.toString(), v))
          : null,
      items: items,
      timeline: timeline,
      deliveryPartner: parsePartner(json['deliveryPartner']),
      shipments: shipments,
      vendorSplits: splits,
      invoices: invoices,
      refundSummary: parseRefundSummary(json['refundSummary']),
      rewardSummary: parseRewardSummary(
        json['rewardSummary'],
        fallbackItems: items,
        orderStatus: (json['status'] ?? 'ORDER_PLACED').toString().trim(),
        paymentStatus: (json['paymentStatus'] ?? 'PENDING').toString().trim(),
        fallbackEstimatedPoints: _toInt(json['estimatedRewardPoints']),
        fallbackCreditedPoints: _toInt(json['creditedRewardPoints']),
        fallbackRewardStatus:
            (json['rewardPointsStatus'] ?? '').toString().trim(),
        cancellationReason: json['cancellationReason']?.toString().trim(),
      ),
      returns: returns,
    );
  }

  static CustomerOrdersPage parseOrdersPage(Map<String, dynamic> envelope) {
    final rawList = envelope['data'];
    final list = <CustomerOrderEntity>[];
    if (rawList is List) {
      for (final raw in rawList) {
        if (raw is Map<String, dynamic>) {
          list.add(parseOrder(raw));
        } else if (raw is Map) {
          list.add(parseOrder(raw.map((k, v) => MapEntry(k.toString(), v))));
        }
      }
    }
    final meta = envelope['meta'] is Map
        ? (envelope['meta'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};

    return CustomerOrdersPage(
      items: list,
      total: _toInt(meta['total'], fallback: list.length),
      page: _toInt(meta['page'], fallback: 1),
      limit: _toInt(meta['limit'], fallback: list.length),
      totalPages: _toInt(meta['totalPages'], fallback: 1),
      hasMore: meta['hasMore'] as bool? ?? false,
    );
  }

  static OrderTrackingSnapshot parseTrackingSnapshot(
      Map<String, dynamic> json) {
    final timeline = <OrderTimelineEntry>[];
    if (json['timeline'] is List) {
      for (final raw in json['timeline'] as List) {
        if (raw is Map) {
          timeline.add(
            parseTimelineEntry(raw.map((k, v) => MapEntry(k.toString(), v))),
          );
        }
      }
    }
    final shipments = <OrderShipmentSnapshot>[];
    if (json['shipments'] is List) {
      for (final raw in json['shipments'] as List) {
        if (raw is Map) {
          shipments.add(
            parseShipment(raw.map((k, v) => MapEntry(k.toString(), v))),
          );
        }
      }
    }
    final invoices = <OrderInvoiceInfo>[];
    if (json['invoices'] is List) {
      for (final raw in json['invoices'] as List) {
        if (raw is Map) {
          invoices.add(
            parseInvoice(raw.map((k, v) => MapEntry(k.toString(), v))),
          );
        }
      }
    }
    final splits = <VendorFulfilmentSplit>[];
    if (json['vendorSplits'] is List) {
      for (final raw in json['vendorSplits'] as List) {
        if (raw is Map) {
          splits.add(
            parseVendorSplit(raw.map((k, v) => MapEntry(k.toString(), v))),
          );
        }
      }
    }

    return OrderTrackingSnapshot(
      orderId: (json['orderId'] ?? json['id'] ?? '').toString().trim(),
      orderNumber: (json['orderNumber'] ?? '').toString().trim(),
      status: (json['status'] ?? 'ORDER_PLACED').toString().trim(),
      paymentStatus: (json['paymentStatus'] ?? 'PENDING').toString().trim(),
      estimatedDeliveryTime: json['estimatedDeliveryTime']?.toString().trim(),
      deliveredAt: json['deliveredAt']?.toString().trim(),
      timeline: timeline,
      deliveryPartner: parsePartner(json['deliveryPartner']),
      destinationAddress:
          _parseAddressSnapshot(json['destination'] ?? json['deliveryAddress']),
      destinationCoordinates: _parseCoord(json['destinationCoordinates']),
      shipments: shipments,
      invoices: invoices,
      vendorSplits: splits,
      refundSummary: parseRefundSummary(json['refundSummary']),
      canCancel: json['canCancel'] as bool? ?? false,
    );
  }

  static CancelEligibilitySnapshot parseCancelEligibility(
    Map<String, dynamic> json,
  ) {
    final reasons = <CancellationReasonOption>[];
    if (json['allowedReasons'] is List) {
      for (final raw in json['allowedReasons'] as List) {
        if (raw is Map) {
          reasons.add(
            CancellationReasonOption(
              code: (raw['code'] ?? 'OTHER').toString().trim(),
              label: (raw['label'] ?? 'Other reason').toString().trim(),
            ),
          );
        }
      }
    }
    final preview = json['refundPreview'] is Map
        ? (json['refundPreview'] as Map)
            .map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};

    return CancelEligibilitySnapshot(
      orderId: (json['orderId'] ?? '').toString().trim(),
      orderNumber: (json['orderNumber'] ?? '').toString().trim(),
      status: (json['status'] ?? '').toString().trim(),
      canCancel: json['canCancel'] as bool? ?? false,
      blockingReason: json['blockingReason']?.toString().trim(),
      allowedReasons: reasons,
      willRefund: preview['willRefund'] as bool? ?? false,
      totalRefund: _toDouble(preview['totalRefund']),
      walletRefund: _toDouble(preview['walletRefund']),
      gatewayRefund: _toDouble(preview['gatewayRefund']),
      refundDestination:
          (preview['refundDestination'] ?? 'NONE').toString().trim(),
    );
  }
}
