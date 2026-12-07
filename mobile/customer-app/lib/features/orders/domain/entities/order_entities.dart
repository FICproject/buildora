import '../../../addresses/domain/entities/address_entities.dart';

enum OrdersListTab {
  all,
  active,
  delivered,
  cancelled;

  String get label => switch (this) {
        OrdersListTab.all => 'All Orders',
        OrdersListTab.active => 'Active',
        OrdersListTab.delivered => 'Delivered',
        OrdersListTab.cancelled => 'Cancelled',
      };

  String? get backendTabQuery => switch (this) {
        OrdersListTab.all => null,
        OrdersListTab.active => 'ACTIVE',
        OrdersListTab.delivered => 'DELIVERED',
        OrdersListTab.cancelled => 'CANCELLED',
      };
}

class GeoCoordinatePoint {
  final double latitude;
  final double longitude;

  const GeoCoordinatePoint({
    required this.latitude,
    required this.longitude,
  });

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      (latitude != 0 || longitude != 0) &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
}

class OrderItemSnapshot {
  final String productId;
  final String? variantId;
  final String sku;
  final String variantLabel;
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
  final int shortageQuantity;
  final int rewardPointsPerUnit;
  final int totalEstimatedRewardPoints;

  const OrderItemSnapshot({
    required this.productId,
    this.variantId,
    this.sku = '',
    this.variantLabel = '',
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
    this.vendorId = '',
    this.vendorName = 'Verified Supplier',
    this.shortageQuantity = 0,
    this.rewardPointsPerUnit = 0,
    this.totalEstimatedRewardPoints = 0,
  });
}

class OrderTimelineEntry {
  final String status;
  final String title;
  final String description;
  final String timestamp;
  final bool completed;

  const OrderTimelineEntry({
    required this.status,
    required this.title,
    this.description = '',
    this.timestamp = '',
    this.completed = true,
  });
}

class OrderDeliveryPartnerInfo {
  final String name;
  final String firstName;
  final String? partnerName;
  final String? vehicleType;
  final String? vehicleNumber;
  final String? dispatchHub;
  final String? maskedPhone;
  final bool contactAvailable;
  final String status;

  const OrderDeliveryPartnerInfo({
    required this.name,
    required this.firstName,
    this.partnerName,
    this.vehicleType,
    this.vehicleNumber,
    this.dispatchHub,
    this.maskedPhone,
    this.contactAvailable = false,
    this.status = '',
  });
}

class OrderShipmentSnapshot {
  final String id;
  final String orderNumber;
  final String? vendorOrderId;
  final String? vendorId;
  final String status;
  final String? partnerName;
  final String? driverFirstName;
  final String? maskedDriverPhone;
  final String? vehicleType;
  final String? vehicleNumber;
  final String? dispatchHub;
  final String? pickupWarehouseName;
  final String? pickupAddress;
  final GeoCoordinatePoint? pickupCoordinates;
  final GeoCoordinatePoint? liveCoordinates;
  final String? lastKnownLocation;
  final String? lastLocationUpdatedAt;
  final bool isLiveLocationStale;
  final String? estimatedArrivalTime;
  final double? totalWeightKg;
  final int? packageCount;
  final String? deliveryOtp;
  final bool otpAvailable;
  final String? deliveredAt;
  final String? recipientName;
  final String? proofOfDeliveryUrl;
  final String? delayReason;
  final List<OrderTimelineEntry> trackingEvents;

  const OrderShipmentSnapshot({
    required this.id,
    this.orderNumber = '',
    this.vendorOrderId,
    this.vendorId,
    required this.status,
    this.partnerName,
    this.driverFirstName,
    this.maskedDriverPhone,
    this.vehicleType,
    this.vehicleNumber,
    this.dispatchHub,
    this.pickupWarehouseName,
    this.pickupAddress,
    this.pickupCoordinates,
    this.liveCoordinates,
    this.lastKnownLocation,
    this.lastLocationUpdatedAt,
    this.isLiveLocationStale = true,
    this.estimatedArrivalTime,
    this.totalWeightKg,
    this.packageCount,
    this.deliveryOtp,
    this.otpAvailable = false,
    this.deliveredAt,
    this.recipientName,
    this.proofOfDeliveryUrl,
    this.delayReason,
    this.trackingEvents = const [],
  });
}

class OrderInvoiceInfo {
  final String id;
  final String invoiceNumber;
  final String vendorId;
  final String vendorName;
  final String? legalBusinessName;
  final String? gstin;
  final double totalAmount;
  final String issuedAt;
  final bool isCreditNote;

  const OrderInvoiceInfo({
    required this.id,
    required this.invoiceNumber,
    this.vendorId = '',
    this.vendorName = '',
    this.legalBusinessName,
    this.gstin,
    this.totalAmount = 0,
    this.issuedAt = '',
    this.isCreditNote = false,
  });
}

class OrderRewardItemBreakdown {
  final String productId;
  final String productName;
  final int quantity;
  final int rewardPointsPerUnit;
  final int totalPoints;

  const OrderRewardItemBreakdown({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.rewardPointsPerUnit,
    required this.totalPoints,
  });
}

class OrderRewardSummary {
  final bool hasRewards;
  final String status;
  final String statusLabel;
  final String statusMessage;
  final int totalRewardPoints;
  final int creditedRewardPoints;
  final int pendingRewardPoints;
  final int blockedRewardPoints;
  final double pointValueInr;
  final double walletCreditAmountInr;
  final String? reason;
  final List<OrderRewardItemBreakdown> items;

  const OrderRewardSummary({
    this.hasRewards = false,
    this.status = 'NONE',
    this.statusLabel = 'No Rewards',
    this.statusMessage = '',
    this.totalRewardPoints = 0,
    this.creditedRewardPoints = 0,
    this.pendingRewardPoints = 0,
    this.blockedRewardPoints = 0,
    this.pointValueInr = 1,
    this.walletCreditAmountInr = 0,
    this.reason,
    this.items = const [],
  });
}

class VendorFulfilmentSplit {
  final String vendorOrderId;
  final String vendorId;
  final String vendorName;
  final String vendorCity;
  final String? pickupWarehouseName;
  final String? pickupAddressText;
  final GeoCoordinatePoint? pickupCoordinates;
  final String status;
  final List<OrderItemSnapshot> items;
  final List<OrderTimelineEntry> timeline;
  final bool hasShortage;
  final OrderShipmentSnapshot? shipment;
  final OrderInvoiceInfo? invoice;
  final OrderRewardSummary? rewardSummary;
  final String? updatedAt;

  const VendorFulfilmentSplit({
    required this.vendorOrderId,
    required this.vendorId,
    required this.vendorName,
    this.vendorCity = '',
    this.pickupWarehouseName,
    this.pickupAddressText,
    this.pickupCoordinates,
    required this.status,
    this.items = const [],
    this.timeline = const [],
    this.hasShortage = false,
    this.shipment,
    this.invoice,
    this.rewardSummary,
    this.updatedAt,
  });
}

class OrderRefundSummary {
  final bool hasRefund;
  final String? refundStatus;
  final String? refundReason;
  final String? refundDestination; // WALLET | RAZORPAY | MIXED | NONE
  final double walletRefundAmount;
  final double gatewayRefundAmount;
  final String? razorpayRefundId;
  final String? refundUpdatedAt;

  const OrderRefundSummary({
    this.hasRefund = false,
    this.refundStatus,
    this.refundReason,
    this.refundDestination,
    this.walletRefundAmount = 0,
    this.gatewayRefundAmount = 0,
    this.razorpayRefundId,
    this.refundUpdatedAt,
  });

  double get totalRefundAmount => walletRefundAmount + gatewayRefundAmount;
}

class OrderReturnRecord {
  final String id;
  final String vendorId;
  final String status;
  final double totalRefundAmount;
  final String requestedAt;
  final String? comments;

  const OrderReturnRecord({
    required this.id,
    required this.vendorId,
    required this.status,
    this.totalRefundAmount = 0,
    this.requestedAt = '',
    this.comments,
  });
}

class CancellationReasonOption {
  final String code;
  final String label;

  const CancellationReasonOption({
    required this.code,
    required this.label,
  });
}

class CancelEligibilitySnapshot {
  final String orderId;
  final String orderNumber;
  final String status;
  final bool canCancel;
  final String? blockingReason;
  final List<CancellationReasonOption> allowedReasons;
  final bool willRefund;
  final double totalRefund;
  final double walletRefund;
  final double gatewayRefund;
  final String refundDestination;

  const CancelEligibilitySnapshot({
    required this.orderId,
    required this.orderNumber,
    required this.status,
    required this.canCancel,
    this.blockingReason,
    this.allowedReasons = const [],
    this.willRefund = false,
    this.totalRefund = 0,
    this.walletRefund = 0,
    this.gatewayRefund = 0,
    this.refundDestination = 'NONE',
  });
}

class CustomerOrderEntity {
  final String id;
  final String orderNumber;
  final String status;
  final String paymentStatus;
  final String paymentMethod;
  final String createdAt;
  final String updatedAt;
  final String? estimatedDeliveryTime;
  final String? deliveredAt;
  final String deliveryOption;
  final CustomerAddress? deliveryAddress;
  final GeoCoordinatePoint? destinationCoordinates;
  final double subtotal;
  final double itemDiscount;
  final double couponDiscount;
  final String? couponCode;
  final double walletUsed;
  final double deliveryFee;
  final double handlingFee;
  final double unloadingFee;
  final double gstTotal;
  final double grandTotal;
  final double payableAmount;
  final bool isBusinessOrder;
  final String? gstin;
  final String? companyName;
  final String? razorpayPaymentId;
  final bool canCancel;
  final bool canRetryPayment;
  final String? cancellationReason;
  final String? cancelledAt;
  final Map<String, dynamic>? issueReported;
  final List<OrderItemSnapshot> items;
  final List<OrderTimelineEntry> timeline;
  final OrderDeliveryPartnerInfo? deliveryPartner;
  final List<OrderShipmentSnapshot> shipments;
  final List<VendorFulfilmentSplit> vendorSplits;
  final List<OrderInvoiceInfo> invoices;
  final OrderRefundSummary refundSummary;
  final OrderRewardSummary rewardSummary;
  final List<OrderReturnRecord> returns;

  const CustomerOrderEntity({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.createdAt,
    required this.updatedAt,
    this.estimatedDeliveryTime,
    this.deliveredAt,
    this.deliveryOption = 'ASAP_60',
    this.deliveryAddress,
    this.destinationCoordinates,
    this.subtotal = 0,
    this.itemDiscount = 0,
    this.couponDiscount = 0,
    this.couponCode,
    this.walletUsed = 0,
    this.deliveryFee = 0,
    this.handlingFee = 0,
    this.unloadingFee = 0,
    this.gstTotal = 0,
    this.grandTotal = 0,
    this.payableAmount = 0,
    this.isBusinessOrder = false,
    this.gstin,
    this.companyName,
    this.razorpayPaymentId,
    this.canCancel = false,
    this.canRetryPayment = false,
    this.cancellationReason,
    this.cancelledAt,
    this.issueReported,
    this.items = const [],
    this.timeline = const [],
    this.deliveryPartner,
    this.shipments = const [],
    this.vendorSplits = const [],
    this.invoices = const [],
    this.refundSummary = const OrderRefundSummary(),
    this.rewardSummary = const OrderRewardSummary(),
    this.returns = const [],
  });

  int get totalQuantity => items.fold(0, (sum, it) => sum + it.quantity);

  int get vendorCount {
    if (vendorSplits.isNotEmpty) return vendorSplits.length;
    final ids =
        items.map((e) => e.vendorId).where((id) => id.isNotEmpty).toSet();
    return ids.isEmpty ? 1 : ids.length;
  }

  String get primaryVendorLabel {
    if (vendorSplits.length > 1) return '${vendorSplits.length} Suppliers';
    if (vendorSplits.length == 1) return vendorSplits.first.vendorName;
    if (items.isNotEmpty && items.first.vendorName.isNotEmpty) {
      return items.first.vendorName;
    }
    return 'Verified Supplier';
  }

  double get amountPaid => paymentStatus.toUpperCase() == 'PAID'
      ? (payableAmount > 0 || walletUsed > 0 ? payableAmount : grandTotal)
      : 0;

  double get outstandingAmount => paymentStatus.toUpperCase() == 'PAID' ||
          status.toUpperCase() == 'CANCELLED' ||
          status.toUpperCase() == 'REFUNDED'
      ? 0
      : payableAmount;

  bool get isTerminalState {
    final s = status.toUpperCase();
    return s == 'DELIVERED' ||
        s == 'COMPLETED' ||
        s == 'CANCELLED' ||
        s == 'REJECTED' ||
        s == 'RETURNED' ||
        s == 'REFUNDED';
  }

  bool get canRequestReturn {
    final s = status.toUpperCase();
    return s == 'DELIVERED' || s == 'COMPLETED' || s == 'PARTIALLY_DELIVERED';
  }
}

class CustomerOrdersPage {
  final List<CustomerOrderEntity> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final bool hasMore;

  const CustomerOrdersPage({
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
    required this.hasMore,
  });
}

class OrderTrackingSnapshot {
  final String orderId;
  final String orderNumber;
  final String status;
  final String paymentStatus;
  final String? estimatedDeliveryTime;
  final String? deliveredAt;
  final List<OrderTimelineEntry> timeline;
  final OrderDeliveryPartnerInfo? deliveryPartner;
  final CustomerAddress? destinationAddress;
  final GeoCoordinatePoint? destinationCoordinates;
  final List<OrderShipmentSnapshot> shipments;
  final List<OrderInvoiceInfo> invoices;
  final List<VendorFulfilmentSplit> vendorSplits;
  final OrderRefundSummary refundSummary;
  final bool canCancel;

  const OrderTrackingSnapshot({
    required this.orderId,
    required this.orderNumber,
    required this.status,
    required this.paymentStatus,
    this.estimatedDeliveryTime,
    this.deliveredAt,
    this.timeline = const [],
    this.deliveryPartner,
    this.destinationAddress,
    this.destinationCoordinates,
    this.shipments = const [],
    this.invoices = const [],
    this.vendorSplits = const [],
    this.refundSummary = const OrderRefundSummary(),
    this.canCancel = false,
  });

  bool get isCompletedOrCancelled {
    final s = status.toUpperCase();
    return s == 'DELIVERED' ||
        s == 'COMPLETED' ||
        s == 'CANCELLED' ||
        s == 'REJECTED' ||
        s == 'RETURNED' ||
        s == 'REFUNDED';
  }
}
