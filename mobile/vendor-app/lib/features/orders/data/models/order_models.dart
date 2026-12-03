import 'package:equatable/equatable.dart';

enum OrderStatusBucket {
  all('ALL', 'All Orders'),
  newOrders('NEW', 'New / Pending'),
  accepted('ACCEPTED', 'Accepted'),
  preparing('PREPARING', 'Processing'),
  readyForPickup('READY_FOR_PICKUP', 'Ready for Pickup'),
  pickedUp('PICKED_UP', 'Picked Up'),
  outForDelivery('OUT_FOR_DELIVERY', 'Out for Delivery'),
  delivered('DELIVERED', 'Completed'),
  rejected('REJECTED', 'Rejected'),
  cancelled('CANCELLED', 'Cancelled'),
  rejectedCancelled('REJECTED_CANCELLED', 'Rejected & Cancelled');

  const OrderStatusBucket(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static OrderStatusBucket fromApi(String? raw, {String? rawStatus}) {
    final norm = (raw ?? '').trim().toUpperCase();
    if (norm == 'REJECTED_CANCELLED' &&
        (rawStatus ?? '').toUpperCase() == 'REJECTED') {
      return OrderStatusBucket.rejected;
    }
    if (norm == 'REJECTED_CANCELLED' &&
        (rawStatus ?? '').toUpperCase() == 'CANCELLED') {
      return OrderStatusBucket.cancelled;
    }
    if (norm == 'COMPLETED') return OrderStatusBucket.delivered;
    if (norm == 'VENDOR_ACCEPTED' || norm == 'CONFIRMED') {
      return OrderStatusBucket.accepted;
    }
    if (norm == 'ORDER_PLACED' ||
        norm == 'PAYMENT_VERIFIED' ||
        norm == 'PAYMENT_PENDING') {
      return OrderStatusBucket.newOrders;
    }
    if (norm == 'PROCESSING' ||
        norm == 'PICKING_IN_PROGRESS' ||
        norm == 'PACKING_IN_PROGRESS' ||
        norm == 'PACKED') {
      return OrderStatusBucket.preparing;
    }
    if (norm == 'READY_FOR_DISPATCH') return OrderStatusBucket.readyForPickup;
    if (norm == 'DISPATCHED' || norm == 'IN_TRANSIT') {
      return OrderStatusBucket.pickedUp;
    }
    return OrderStatusBucket.values.firstWhere(
      (b) => b.apiValue == norm,
      orElse: () => OrderStatusBucket.newOrders,
    );
  }
}

enum OrderPaymentStatus {
  all('ALL', 'All Payments'),
  pending('PENDING', 'Pending'),
  authorized('AUTHORIZED', 'Authorized'),
  paid('PAID', 'Captured / Paid'),
  failed('FAILED', 'Failed'),
  refundInitiated('REFUND_INITIATED', 'Refund Initiated'),
  partiallyRefunded('PARTIALLY_REFUNDED', 'Partially Refunded'),
  refunded('REFUNDED', 'Refunded');

  const OrderPaymentStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static OrderPaymentStatus fromApi(String? raw) {
    final norm = (raw ?? '').trim().toUpperCase();
    if (norm == 'CAPTURED' || norm == 'SUCCESS') return OrderPaymentStatus.paid;
    return OrderPaymentStatus.values.firstWhere(
      (s) => s.apiValue == norm,
      orElse: () => OrderPaymentStatus.pending,
    );
  }
}

enum OrderSortOrder {
  newest('newest', 'Newest First'),
  oldest('oldest', 'Oldest First');

  const OrderSortOrder(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

class OrderSummaryCounts extends Equatable {
  const OrderSummaryCounts({
    this.totalOrders = 0,
    this.newOrders = 0,
    this.accepted = 0,
    this.preparing = 0,
    this.readyForPickup = 0,
    this.pickedUp = 0,
    this.outForDelivery = 0,
    this.delivered = 0,
    this.rejectedCount = 0,
    this.cancelledCount = 0,
    this.rejectedCancelled = 0,
  });

  final int totalOrders;
  final int newOrders;
  final int accepted;
  final int preparing;
  final int readyForPickup;
  final int pickedUp;
  final int outForDelivery;
  final int delivered;
  final int rejectedCount;
  final int cancelledCount;
  final int rejectedCancelled;

  int get activeFulfilmentCount => newOrders + accepted + preparing;

  factory OrderSummaryCounts.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const OrderSummaryCounts();
    return OrderSummaryCounts(
      totalOrders: _toInt(json['totalOrders']) ?? 0,
      newOrders: _toInt(json['newOrders']) ?? 0,
      accepted: _toInt(json['accepted']) ?? 0,
      preparing: _toInt(json['preparing']) ?? 0,
      readyForPickup: _toInt(json['readyForPickup']) ?? 0,
      pickedUp: _toInt(json['pickedUp']) ?? 0,
      outForDelivery: _toInt(json['outForDelivery']) ?? 0,
      delivered: _toInt(json['delivered']) ?? 0,
      rejectedCount: _toInt(json['rejectedCount']) ?? 0,
      cancelledCount: _toInt(json['cancelledCount']) ?? 0,
      rejectedCancelled: _toInt(json['rejectedCancelled']) ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        totalOrders,
        newOrders,
        accepted,
        preparing,
        readyForPickup,
        pickedUp,
        outForDelivery,
        delivered,
        rejectedCount,
        cancelledCount,
        rejectedCancelled,
      ];
}

class OrderItemModel extends Equatable {
  const OrderItemModel({
    required this.productId,
    required this.name,
    this.sku = '',
    this.brand = '',
    this.category = '',
    required this.quantity,
    this.unit = 'Unit',
    this.packSize,
    required this.unitPrice,
    this.gstRate = 18,
    this.taxableAmount = 0,
    this.gstAmount = 0,
    required this.totalAmount,
    this.imageUrl,
    this.weightKg,
    this.dimensions,
    this.fragile,
    this.handlingInstructions,
    this.loadingInstructions,
    this.specifications = const <String, String>{},
    this.pickedQuantity,
    this.shortageQuantity,
    this.shortageReason,
    this.eligibleLocationIds = const <String>[],
    this.stockCount = 0,
    this.reservedStock = 0,
    this.availableStock = 0,
    this.stockReservationStatus = 'RESERVED',
    this.variantName,
    this.selectedAttributes = const <String, String>{},
  });

  final String productId;
  final String name;
  final String sku;
  final String brand;
  final String category;
  final int quantity;
  final String unit;
  final String? packSize;
  final double unitPrice;
  final int gstRate;
  final double taxableAmount;
  final double gstAmount;
  final double totalAmount;
  final String? imageUrl;
  final double? weightKg;
  final String? dimensions;
  final bool? fragile;
  final String? handlingInstructions;
  final String? loadingInstructions;
  final Map<String, String> specifications;
  final int? pickedQuantity;
  final int? shortageQuantity;
  final String? shortageReason;
  final List<String> eligibleLocationIds;
  final int stockCount;
  final int reservedStock;
  final int availableStock;
  final String stockReservationStatus;
  final String? variantName;
  final Map<String, String> selectedAttributes;

  bool get hasStockIssue =>
      stockReservationStatus == 'INSUFFICIENT' ||
      stockReservationStatus == 'UNAVAILABLE';

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    final rawAttrs = json['selectedAttributes'];
    final attrs = <String, String>{};
    if (rawAttrs is Map) {
      rawAttrs.forEach((k, v) {
        if (k != null && v != null && v.toString().trim().isNotEmpty) {
          attrs[k.toString()] = v.toString();
        }
      });
    }
    final rawSpecs = json['specifications'];
    final specs = <String, String>{};
    if (rawSpecs is Map) {
      rawSpecs.forEach((k, v) {
        if (k != null && v != null && v.toString().trim().isNotEmpty) {
          specs[k.toString()] = v.toString();
        }
      });
    }
    final rawEligible = json['eligibleLocationIds'];
    final eligibleLocs = rawEligible is List
        ? rawEligible.map((e) => e.toString()).toList()
        : const <String>[];

    return OrderItemModel(
      productId: json['productId']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Item',
      sku: json['sku']?.toString() ?? '',
      brand: json['brand']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      quantity: _toInt(json['quantity']) ?? 1,
      unit: json['unit']?.toString() ?? 'Unit',
      packSize: json['packSize']?.toString(),
      unitPrice: _toDouble(json['unitPrice'] ?? json['price']) ?? 0,
      gstRate: _toInt(json['gstRate']) ?? 18,
      taxableAmount: _toDouble(json['taxableAmount']) ?? 0,
      gstAmount: _toDouble(json['gstAmount']) ?? 0,
      totalAmount: _toDouble(json['totalAmount'] ?? json['totalPrice']) ?? 0,
      imageUrl: json['image']?.toString(),
      weightKg: _toDouble(json['weightKg']),
      dimensions: json['dimensions']?.toString(),
      fragile: json['fragile'] is bool ? json['fragile'] as bool : null,
      handlingInstructions: json['handlingInstructions']?.toString(),
      loadingInstructions: json['loadingInstructions']?.toString(),
      specifications: specs,
      pickedQuantity: _toInt(json['pickedQuantity']),
      shortageQuantity: _toInt(json['shortageQuantity']),
      shortageReason: json['shortageReason']?.toString(),
      eligibleLocationIds: eligibleLocs,
      stockCount: _toInt(json['stockCount']) ?? 0,
      reservedStock: _toInt(json['reservedStock']) ?? 0,
      availableStock: _toInt(json['availableStock']) ?? 0,
      stockReservationStatus:
          (json['stockReservationStatus']?.toString() ?? 'RESERVED')
              .toUpperCase(),
      variantName: json['variantName']?.toString(),
      selectedAttributes: attrs,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        productId,
        name,
        sku,
        quantity,
        unitPrice,
        totalAmount,
        stockReservationStatus,
      ];
}

class OrderDeliveryAddress extends Equatable {
  const OrderDeliveryAddress({
    this.recipientName = '',
    this.mobile = '',
    this.building = '',
    this.street = '',
    this.area = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.instructions = '',
  });

  final String recipientName;
  final String mobile;
  final String building;
  final String street;
  final String area;
  final String city;
  final String state;
  final String pincode;
  final String instructions;

  String get formatted {
    final parts = <String>[
      building,
      street,
      area,
      city,
      state,
      pincode,
    ].where((s) => s.trim().isNotEmpty).toList();
    return parts.isEmpty ? 'Address on file' : parts.join(', ');
  }

  factory OrderDeliveryAddress.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const OrderDeliveryAddress();
    return OrderDeliveryAddress(
      recipientName: json['recipientName']?.toString() ?? '',
      mobile: json['mobile']?.toString() ?? '',
      building: json['building']?.toString() ?? '',
      street: json['street']?.toString() ?? '',
      area: json['area']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      pincode: json['pincode']?.toString() ?? '',
      instructions: json['instructions']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => <Object?>[
        recipientName,
        building,
        street,
        city,
        state,
        pincode,
        instructions,
      ];
}

class OrderWarehouseOption extends Equatable {
  const OrderWarehouseOption({
    required this.id,
    required this.name,
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.address = '',
    this.isPrimary = false,
  });

  final String id;
  final String name;
  final String city;
  final String state;
  final String pincode;
  final String address;
  final bool isPrimary;

  factory OrderWarehouseOption.fromJson(Map<String, dynamic> json) {
    return OrderWarehouseOption(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Pickup Location',
      city: json['city']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      pincode: json['pincode']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      isPrimary: json['isPrimary'] == true,
    );
  }

  @override
  List<Object?> get props => <Object?>[id, name, city, pincode, isPrimary];
}

class OrderPickupLocation extends Equatable {
  const OrderPickupLocation({
    this.warehouseId = '',
    this.warehouseName = '',
    this.address = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.locationStockMapped = true,
    this.warning,
    this.eligibleWarehouseIds = const <String>[],
    this.activeWarehouses = const <OrderWarehouseOption>[],
  });

  final String warehouseId;
  final String warehouseName;
  final String address;
  final String city;
  final String state;
  final String pincode;
  final bool locationStockMapped;
  final String? warning;
  final List<String> eligibleWarehouseIds;
  final List<OrderWarehouseOption> activeWarehouses;

  factory OrderPickupLocation.fromJson(
    Map<String, dynamic>? json, {
    String? fallbackId,
    String? fallbackName,
    String? fallbackAddress,
  }) {
    if (json == null || json.isEmpty) {
      return OrderPickupLocation(
        warehouseId: fallbackId ?? '',
        warehouseName: fallbackName ?? 'Registered Business Address',
        address: fallbackAddress ?? 'Registered Business Address',
      );
    }
    final rawWhs = (json['activeWarehouses'] as List<dynamic>? ??
            const <dynamic>[])
        .whereType<Map>()
        .map((e) => OrderWarehouseOption.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final rawEligible =
        (json['eligibleWarehouseIds'] as List<dynamic>? ?? const <dynamic>[])
            .map((e) => e.toString())
            .toList();

    return OrderPickupLocation(
      warehouseId: json['warehouseId']?.toString() ?? (fallbackId ?? ''),
      warehouseName: json['warehouseName']?.toString() ??
          (fallbackName ?? 'Registered Business Address'),
      address: json['address']?.toString() ??
          (fallbackAddress ?? 'Registered Business Address'),
      city: json['city']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      pincode: json['pincode']?.toString() ?? '',
      locationStockMapped: json['locationStockMapped'] != false,
      warning: json['warning']?.toString(),
      eligibleWarehouseIds: rawEligible,
      activeWarehouses: rawWhs,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        warehouseId,
        warehouseName,
        address,
        city,
        state,
        pincode,
        locationStockMapped,
        warning,
        eligibleWarehouseIds,
        activeWarehouses,
      ];
}

class OrderDeliveryPartner extends Equatable {
  const OrderDeliveryPartner({
    this.partnerId = '',
    this.partnerName = '',
    this.driverName = '',
    this.driverPhone = '',
    this.vehicleNumber = '',
    this.vehicleType = '',
    this.assignmentStatus = 'ASSIGNED',
    this.assignedAt,
    this.pickedUpAt,
    this.deliveredAt,
  });

  final String partnerId;
  final String partnerName;
  final String driverName;
  final String driverPhone;
  final String vehicleNumber;
  final String vehicleType;
  final String assignmentStatus;
  final String? assignedAt;
  final String? pickedUpAt;
  final String? deliveredAt;

  factory OrderDeliveryPartner.fromJson(Map<String, dynamic> json) {
    return OrderDeliveryPartner(
      partnerId: json['partnerId']?.toString() ?? '',
      partnerName: json['partnerName']?.toString() ?? 'Delivery Partner',
      driverName: json['driverName']?.toString() ?? '',
      driverPhone: json['driverPhone']?.toString() ?? '',
      vehicleNumber: json['vehicleNumber']?.toString() ?? '',
      vehicleType: json['vehicleType']?.toString() ?? '',
      assignmentStatus: json['assignmentStatus']?.toString() ?? 'ASSIGNED',
      assignedAt: json['assignedAt']?.toString(),
      pickedUpAt: json['pickedUpAt']?.toString(),
      deliveredAt: json['deliveredAt']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        partnerId,
        partnerName,
        driverName,
        vehicleNumber,
        assignmentStatus,
        assignedAt,
      ];
}

class OrderTimelineEntry extends Equatable {
  const OrderTimelineEntry({
    required this.status,
    required this.title,
    this.description,
    this.timestamp,
  });

  final String status;
  final String title;
  final String? description;
  final String? timestamp;

  factory OrderTimelineEntry.fromJson(Map<String, dynamic> json) {
    return OrderTimelineEntry(
      status: json['status']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString(),
      timestamp: json['timestamp']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[status, title, description, timestamp];
}

class OrderStatusHistoryEntry extends Equatable {
  const OrderStatusHistoryEntry({
    required this.newStatus,
    this.previousStatus,
    this.updatedBy,
    this.role,
    this.timestamp,
    this.remarks,
  });

  final String newStatus;
  final String? previousStatus;
  final String? updatedBy;
  final String? role;
  final String? timestamp;
  final String? remarks;

  factory OrderStatusHistoryEntry.fromJson(Map<String, dynamic> json) {
    return OrderStatusHistoryEntry(
      newStatus: json['newStatus']?.toString() ?? '',
      previousStatus: json['previousStatus']?.toString(),
      updatedBy: json['updatedBy']?.toString(),
      role: json['role']?.toString(),
      timestamp: json['timestamp']?.toString(),
      remarks: json['remarks']?.toString(),
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[newStatus, previousStatus, updatedBy, role, timestamp, remarks];
}

class OrderPackingDetails extends Equatable {
  const OrderPackingDetails({
    this.packageCount = 0,
    this.bagCount = 0,
    this.boxCount = 0,
    this.bundleCount = 0,
    this.pieceCount = 0,
    this.palletCount = 0,
    this.totalWeightKg = 0,
    this.dimensions = '',
    this.fragileHandling = false,
    this.loadingRequirements = '',
    this.notes = '',
    this.packedAt,
  });

  final int packageCount;
  final int bagCount;
  final int boxCount;
  final int bundleCount;
  final int pieceCount;
  final int palletCount;
  final double totalWeightKg;
  final String dimensions;
  final bool fragileHandling;
  final String loadingRequirements;
  final String notes;
  final String? packedAt;

  factory OrderPackingDetails.fromJson(Map<String, dynamic> json) {
    return OrderPackingDetails(
      packageCount: _toInt(json['packageCount']) ?? 0,
      bagCount: _toInt(json['bagCount']) ?? 0,
      boxCount: _toInt(json['boxCount']) ?? 0,
      bundleCount: _toInt(json['bundleCount']) ?? 0,
      pieceCount: _toInt(json['pieceCount']) ?? 0,
      palletCount: _toInt(json['palletCount']) ?? 0,
      totalWeightKg: _toDouble(json['totalWeightKg']) ?? 0,
      dimensions: json['dimensions']?.toString() ?? '',
      fragileHandling: json['fragileHandling'] == true,
      loadingRequirements: json['loadingRequirements']?.toString() ?? '',
      notes: json['notes']?.toString() ?? '',
      packedAt: json['packedAt']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        packageCount,
        bagCount,
        boxCount,
        bundleCount,
        pieceCount,
        palletCount,
        totalWeightKg,
        dimensions,
        fragileHandling,
        loadingRequirements,
        packedAt,
      ];
}

class OrderShortageItem extends Equatable {
  const OrderShortageItem({
    required this.productId,
    required this.name,
    required this.ordered,
    required this.picked,
    required this.reason,
  });

  final String productId;
  final String name;
  final int ordered;
  final int picked;
  final String reason;

  factory OrderShortageItem.fromJson(Map<String, dynamic> json) {
    return OrderShortageItem(
      productId: json['productId']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Item',
      ordered: _toInt(json['ordered']) ?? 0,
      picked: _toInt(json['picked']) ?? 0,
      reason: json['reason']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[productId, name, ordered, picked, reason];
}

class OrderAllowedActions extends Equatable {
  const OrderAllowedActions({
    this.canAccept = false,
    this.canReject = false,
    this.canStartPreparing = false,
    this.canConfirmPicking = false,
    this.canConfirmPacking = false,
    this.canMarkReadyForPickup = false,
    this.canViewPackingSlip = true,
    this.cannotAcceptReason,
  });

  final bool canAccept;
  final bool canReject;
  final bool canStartPreparing;
  final bool canConfirmPicking;
  final bool canConfirmPacking;
  final bool canMarkReadyForPickup;
  final bool canViewPackingSlip;
  final String? cannotAcceptReason;

  factory OrderAllowedActions.fromJson(Map<String, dynamic> json) {
    return OrderAllowedActions(
      canAccept: json['canAccept'] == true,
      canReject: json['canReject'] == true,
      canStartPreparing: json['canStartPreparing'] == true,
      canConfirmPicking: json['canConfirmPicking'] == true,
      canConfirmPacking: json['canConfirmPacking'] == true,
      canMarkReadyForPickup: json['canMarkReadyForPickup'] == true,
      canViewPackingSlip: json['canViewPackingSlip'] != false,
      cannotAcceptReason: json['cannotAcceptReason']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        canAccept,
        canReject,
        canStartPreparing,
        canConfirmPicking,
        canConfirmPacking,
        canMarkReadyForPickup,
        canViewPackingSlip,
        cannotAcceptReason,
      ];
}

class VendorOrderModel extends Equatable {
  const VendorOrderModel({
    required this.id,
    required this.orderNumber,
    this.vendorId = '',
    required this.rawStatus,
    required this.statusBucket,
    this.paymentMethod = 'COD',
    this.paymentStatus = OrderPaymentStatus.pending,
    this.refundStatus,
    this.subtotal = 0,
    this.gstAmount = 0,
    this.discountAmount = 0,
    this.shippingCharges = 0,
    this.totalAmount = 0,
    this.parentOrderTotal = 0,
    this.isMultiVendorOrder = false,
    this.customerName = 'Customer',
    this.customerPhone = '',
    this.deliveryInstructions = '',
    this.deliverySpeed = 'ASAP_60',
    this.rejectionReason,
    this.cancellationReason,
    this.createdAt = '',
    this.acceptedAt,
    this.preparingAt,
    this.pickingStartedAt,
    this.pickingCompletedAt,
    this.packedAt,
    this.readyForPickupAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.rejectedAt,
    this.cancelledAt,
    this.updatedAt,
    this.items = const <OrderItemModel>[],
    this.deliveryAddress = const OrderDeliveryAddress(),
    this.pickupLocation = const OrderPickupLocation(),
    this.packingDetails,
    this.hasShortage = false,
    this.shortageReport = const <OrderShortageItem>[],
    this.recommendedVehicle,
    this.allowedActions,
    this.shipmentId,
    this.deliveryPartner,
    this.timeline = const <OrderTimelineEntry>[],
    this.statusHistory = const <OrderStatusHistoryEntry>[],
    this.stockReservationConfirmed = false,
    this.stockReleased = false,
    this.eligiblePartnersCount,
  });

  final String id;
  final String orderNumber;
  final String vendorId;
  final String rawStatus;
  final OrderStatusBucket statusBucket;
  final String paymentMethod;
  final OrderPaymentStatus paymentStatus;
  final String? refundStatus;
  final double subtotal;
  final double gstAmount;
  final double discountAmount;
  final double shippingCharges;
  final double totalAmount;
  final double parentOrderTotal;
  final bool isMultiVendorOrder;
  final String customerName;
  final String customerPhone;
  final String deliveryInstructions;
  final String deliverySpeed;
  final String? rejectionReason;
  final String? cancellationReason;
  final String createdAt;
  final String? acceptedAt;
  final String? preparingAt;
  final String? pickingStartedAt;
  final String? pickingCompletedAt;
  final String? packedAt;
  final String? readyForPickupAt;
  final String? pickedUpAt;
  final String? deliveredAt;
  final String? rejectedAt;
  final String? cancelledAt;
  final String? updatedAt;
  final List<OrderItemModel> items;
  final OrderDeliveryAddress deliveryAddress;
  final OrderPickupLocation pickupLocation;
  final OrderPackingDetails? packingDetails;
  final bool hasShortage;
  final List<OrderShortageItem> shortageReport;
  final String? recommendedVehicle;
  final OrderAllowedActions? allowedActions;
  final String? shipmentId;
  final OrderDeliveryPartner? deliveryPartner;
  final List<OrderTimelineEntry> timeline;
  final List<OrderStatusHistoryEntry> statusHistory;
  final bool stockReservationConfirmed;
  final bool stockReleased;
  final int? eligiblePartnersCount;

  bool get isRejected => rawStatus.toUpperCase() == 'REJECTED';
  bool get isCancelled => rawStatus.toUpperCase() == 'CANCELLED';
  bool get isTerminalNegative => isRejected || isCancelled;

  int get totalItemQuantity =>
      items.fold<int>(0, (sum, item) => sum + item.quantity);

  String get itemsSummaryLabel {
    if (items.isEmpty) return 'No items';
    if (items.length == 1) {
      final first = items.first;
      return '${first.name} (${first.quantity} ${first.unit})';
    }
    return '${items.first.name} + ${items.length - 1} more item(s)';
  }

  factory VendorOrderModel.fromJson(Map<String, dynamic> json) {
    final rawSt = json['status']?.toString() ?? 'NEW';
    final rawBucket = json['statusBucket']?.toString() ?? rawSt;
    final parsedItems = (json['items'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map((e) => OrderItemModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final totalAmt = _toDouble(json['totalAmount']) ?? 0;

    return VendorOrderModel(
      id: json['id']?.toString() ?? '',
      orderNumber:
          json['orderNumber']?.toString() ?? json['id']?.toString() ?? '',
      vendorId: json['vendorId']?.toString() ?? '',
      rawStatus: rawSt,
      statusBucket: OrderStatusBucket.fromApi(rawBucket, rawStatus: rawSt),
      paymentMethod: (json['paymentMethod']?.toString() ?? 'COD').toUpperCase(),
      paymentStatus:
          OrderPaymentStatus.fromApi(json['paymentStatus']?.toString()),
      refundStatus: json['refundStatus']?.toString(),
      subtotal: _toDouble(json['subtotal']) ?? 0,
      gstAmount: _toDouble(json['gstAmount'] ?? json['gstTotal']) ?? 0,
      discountAmount:
          _toDouble(json['discountAmount'] ?? json['discount']) ?? 0,
      shippingCharges: _toDouble(json['shippingCharges']) ?? 0,
      totalAmount: totalAmt,
      parentOrderTotal: _toDouble(json['parentOrderTotal']) ?? totalAmt,
      isMultiVendorOrder: json['isMultiVendorOrder'] == true,
      customerName: json['customerName']?.toString() ?? 'Customer',
      customerPhone: json['customerPhone']?.toString() ?? '',
      deliveryInstructions: json['deliveryInstructions']?.toString() ?? '',
      deliverySpeed: json['deliverySpeed']?.toString() ?? 'ASAP_60',
      rejectionReason: json['rejectionReason']?.toString(),
      cancellationReason: json['cancellationReason']?.toString(),
      createdAt: json['createdAt']?.toString() ?? '',
      acceptedAt: json['acceptedAt']?.toString(),
      preparingAt: json['preparingAt']?.toString(),
      pickingStartedAt: json['pickingStartedAt']?.toString(),
      pickingCompletedAt: json['pickingCompletedAt']?.toString(),
      packedAt: json['packedAt']?.toString(),
      readyForPickupAt: json['readyForPickupAt']?.toString() ??
          json['readyForDispatchAt']?.toString(),
      pickedUpAt: json['pickedUpAt']?.toString(),
      deliveredAt: json['deliveredAt']?.toString(),
      rejectedAt: json['rejectedAt']?.toString(),
      cancelledAt: json['cancelledAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      items: parsedItems,
      deliveryAddress: OrderDeliveryAddress.fromJson(
        json['deliveryAddress'] is Map
            ? Map<String, dynamic>.from(json['deliveryAddress'] as Map)
            : null,
      ),
      pickupLocation: OrderPickupLocation.fromJson(
        json['pickupLocation'] is Map
            ? Map<String, dynamic>.from(json['pickupLocation'] as Map)
            : null,
        fallbackId: json['pickupWarehouseId']?.toString(),
        fallbackName: json['pickupWarehouseName']?.toString(),
        fallbackAddress: json['pickupAddressSnapshot']?.toString(),
      ),
      packingDetails: json['packingDetails'] is Map
          ? OrderPackingDetails.fromJson(
              Map<String, dynamic>.from(json['packingDetails'] as Map),
            )
          : null,
      hasShortage: json['hasShortage'] == true,
      shortageReport:
          (json['shortageReport'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (e) => OrderShortageItem.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList(),
      recommendedVehicle: json['recommendedVehicle']?.toString(),
      allowedActions: json['allowedActions'] is Map
          ? OrderAllowedActions.fromJson(
              Map<String, dynamic>.from(json['allowedActions'] as Map),
            )
          : null,
      shipmentId: json['shipmentId']?.toString() ??
          (json['shipment'] is Map
              ? (json['shipment'] as Map)['id']?.toString()
              : null),
      deliveryPartner: json['deliveryPartner'] is Map
          ? OrderDeliveryPartner.fromJson(
              Map<String, dynamic>.from(json['deliveryPartner'] as Map),
            )
          : null,
      timeline: (json['timeline'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (e) => OrderTimelineEntry.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
      statusHistory:
          (json['statusHistory'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (e) => OrderStatusHistoryEntry.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(),
      stockReservationConfirmed: json['stockReservationConfirmed'] == true,
      stockReleased: json['stockReleased'] == true,
      eligiblePartnersCount: _toInt(json['eligiblePartnersCount']),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        orderNumber,
        vendorId,
        rawStatus,
        statusBucket,
        paymentStatus,
        refundStatus,
        totalAmount,
        updatedAt,
      ];
}

class OrderListPage extends Equatable {
  const OrderListPage({
    required this.summaryCounts,
    required this.items,
    required this.total,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  final OrderSummaryCounts summaryCounts;
  final List<VendorOrderModel> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  @override
  List<Object?> get props =>
      <Object?>[summaryCounts, items, total, page, limit, totalPages];
}

class OrderMutationResult extends Equatable {
  const OrderMutationResult({
    required this.order,
    required this.message,
    this.idempotentReplay = false,
    this.eligiblePartnersCount,
    this.shipmentId,
  });

  final VendorOrderModel order;
  final String message;
  final bool idempotentReplay;
  final int? eligiblePartnersCount;
  final String? shipmentId;

  @override
  List<Object?> get props => <Object?>[
        order,
        message,
        idempotentReplay,
        eligiblePartnersCount,
        shipmentId,
      ];
}

class OrderPackingSlip extends Equatable {
  const OrderPackingSlip({
    required this.slipNumber,
    required this.generatedAt,
    required this.order,
    this.vendorBusinessName = '',
    this.vendorGstin = '',
    this.assignedHubName = '',
    this.assignedHubAddress = '',
  });

  final String slipNumber;
  final String generatedAt;
  final VendorOrderModel order;
  final String vendorBusinessName;
  final String vendorGstin;
  final String assignedHubName;
  final String assignedHubAddress;

  factory OrderPackingSlip.fromJson(Map<String, dynamic> json) {
    final rawVendor = json['vendor'] is Map
        ? Map<String, dynamic>.from(json['vendor'] as Map)
        : const <String, dynamic>{};
    final rawStore = json['assignedDarkStore'] is Map
        ? Map<String, dynamic>.from(json['assignedDarkStore'] as Map)
        : const <String, dynamic>{};
    final orderMap = json['order'] is Map
        ? Map<String, dynamic>.from(json['order'] as Map)
        : const <String, dynamic>{};

    return OrderPackingSlip(
      slipNumber: json['slipNumber']?.toString() ?? '',
      generatedAt: json['generatedAt']?.toString() ?? '',
      order: VendorOrderModel.fromJson(orderMap),
      vendorBusinessName: rawVendor['businessName']?.toString() ??
          rawVendor['storeName']?.toString() ??
          '',
      vendorGstin: rawVendor['gstin']?.toString() ?? '',
      assignedHubName: rawStore['name']?.toString() ?? '',
      assignedHubAddress: rawStore['address']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => <Object?>[
        slipNumber,
        generatedAt,
        order,
        vendorBusinessName,
        assignedHubName,
      ];
}

int? _toInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}

double? _toDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().trim());
}
