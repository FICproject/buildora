import 'package:equatable/equatable.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';

enum DeliveryRequestStatus {
  pendingResponse,
  accepted,
  rejected,
  expired,
  cancelled;

  static DeliveryRequestStatus fromWire(String? raw) {
    switch ((raw ?? '').trim().toUpperCase()) {
      case 'ACCEPTED':
      case 'ASSIGNED':
        return DeliveryRequestStatus.accepted;
      case 'REJECTED':
        return DeliveryRequestStatus.rejected;
      case 'EXPIRED':
        return DeliveryRequestStatus.expired;
      case 'CANCELLED':
        return DeliveryRequestStatus.cancelled;
      case 'PENDING_RESPONSE':
      case 'OPEN':
      default:
        return DeliveryRequestStatus.pendingResponse;
    }
  }

  String get label => switch (this) {
        DeliveryRequestStatus.pendingResponse => 'Pending Response',
        DeliveryRequestStatus.accepted => 'Accepted',
        DeliveryRequestStatus.rejected => 'Rejected',
        DeliveryRequestStatus.expired => 'Expired',
        DeliveryRequestStatus.cancelled => 'Cancelled',
      };
}

class DeliveryRequestItem extends Equatable {
  final String productId;
  final String sku;
  final String name;
  final String? brand;
  final String unit;
  final int quantity;
  final String? variantName;

  const DeliveryRequestItem({
    required this.productId,
    this.sku = '',
    required this.name,
    this.brand,
    this.unit = 'Unit',
    this.quantity = 1,
    this.variantName,
  });

  @override
  List<Object?> get props => [
        productId,
        sku,
        name,
        brand,
        unit,
        quantity,
        variantName,
      ];
}

class DeliveryPackingInfo extends Equatable {
  final int? packageCount;
  final int? bagCount;
  final int? boxCount;
  final int? bundleCount;
  final int? pieceCount;
  final int? palletCount;
  final double? totalWeightKg;
  final String? dimensions;
  final bool fragileHandling;
  final String? loadingRequirements;
  final String? notes;

  const DeliveryPackingInfo({
    this.packageCount,
    this.bagCount,
    this.boxCount,
    this.bundleCount,
    this.pieceCount,
    this.palletCount,
    this.totalWeightKg,
    this.dimensions,
    this.fragileHandling = false,
    this.loadingRequirements,
    this.notes,
  });

  @override
  List<Object?> get props => [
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
        notes,
      ];
}

class DeliveryPickupInfo extends Equatable {
  final String warehouseId;
  final String warehouseName;
  final String area;
  final String address;
  final String city;
  final String state;
  final String pincode;
  final String? contactPhone;
  final bool contactMasked;
  final String? instructions;

  const DeliveryPickupInfo({
    required this.warehouseId,
    required this.warehouseName,
    required this.area,
    required this.address,
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.contactPhone,
    this.contactMasked = true,
    this.instructions,
  });

  @override
  List<Object?> get props => [
        warehouseId,
        warehouseName,
        area,
        address,
        city,
        state,
        pincode,
        contactPhone,
        contactMasked,
        instructions,
      ];
}

class DeliveryDestinationInfo extends Equatable {
  final String area;
  final String address;
  final String city;
  final String state;
  final String pincode;
  final String? contactName;
  final String? maskedPhone;
  final String? contactPhone;
  final String? instructions;

  const DeliveryDestinationInfo({
    required this.area,
    required this.address,
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.contactName,
    this.maskedPhone,
    this.contactPhone,
    this.instructions,
  });

  @override
  List<Object?> get props => [
        area,
        address,
        city,
        state,
        pincode,
        contactName,
        maskedPhone,
        contactPhone,
        instructions,
      ];
}

class DeliveryVehicleSuitability extends Equatable {
  final String requiredVehicleType;
  final int requiredMaxWeightKg;
  final String? suitabilityNote;
  final String? partnerVehicleType;
  final int? partnerVehicleMaxWeightKg;
  final bool isCompatible;

  const DeliveryVehicleSuitability({
    required this.requiredVehicleType,
    this.requiredMaxWeightKg = 0,
    this.suitabilityNote,
    this.partnerVehicleType,
    this.partnerVehicleMaxWeightKg,
    this.isCompatible = true,
  });

  @override
  List<Object?> get props => [
        requiredVehicleType,
        requiredMaxWeightKg,
        suitabilityNote,
        partnerVehicleType,
        partnerVehicleMaxWeightKg,
        isCompatible,
      ];
}

class DeliveryRequestTiming extends Equatable {
  final String? createdAt;
  final String? readyForPickupAt;
  final String? offeredAt;
  final String? expiresAt;
  final String? acceptedAt;
  final String? rejectedAt;
  final String? rejectionReason;
  final String? cancelledAt;
  final String? cancellationReason;
  final String? estimatedDeliveryTime;

  const DeliveryRequestTiming({
    this.createdAt,
    this.readyForPickupAt,
    this.offeredAt,
    this.expiresAt,
    this.acceptedAt,
    this.rejectedAt,
    this.rejectionReason,
    this.cancelledAt,
    this.cancellationReason,
    this.estimatedDeliveryTime,
  });

  DateTime? get expiresAtDate =>
      expiresAt != null ? DateTime.tryParse(expiresAt!) : null;

  bool isExpiredAt(DateTime now) {
    final exp = expiresAtDate;
    if (exp == null) return false;
    return now.isAfter(exp);
  }

  @override
  List<Object?> get props => [
        createdAt,
        readyForPickupAt,
        offeredAt,
        expiresAt,
        acceptedAt,
        rejectedAt,
        rejectionReason,
        cancelledAt,
        cancellationReason,
        estimatedDeliveryTime,
      ];
}

class DeliveryRequestMetrics extends Equatable {
  final double? distanceKm;
  final int? estimatedMinutes;
  final double? partnerEarning;
  final bool partnerEarningConfigured;

  const DeliveryRequestMetrics({
    this.distanceKm,
    this.estimatedMinutes,
    this.partnerEarning,
    this.partnerEarningConfigured = false,
  });

  @override
  List<Object?> get props => [
        distanceKm,
        estimatedMinutes,
        partnerEarning,
        partnerEarningConfigured,
      ];
}

class DeliveryRequestEntity extends Equatable {
  final String vendorOrderId;
  final String orderNumber;
  final String parentOrderId;
  final String vendorId;
  final String vendorName;
  final String orderStatus;
  final String? shipmentId;
  final String? shipmentStatus;
  final DeliveryRequestStatus requestStatus;
  final bool canAccept;
  final bool canReject;
  final List<DeliveryRequestItem> items;
  final String productSummary;
  final DeliveryPackingInfo packing;
  final DeliveryPickupInfo pickup;
  final DeliveryDestinationInfo delivery;
  final DeliveryVehicleSuitability vehicle;
  final DeliveryRequestTiming timing;
  final DeliveryRequestMetrics metrics;

  const DeliveryRequestEntity({
    required this.vendorOrderId,
    required this.orderNumber,
    required this.parentOrderId,
    required this.vendorId,
    required this.vendorName,
    required this.orderStatus,
    this.shipmentId,
    this.shipmentStatus,
    required this.requestStatus,
    this.canAccept = false,
    this.canReject = false,
    this.items = const [],
    this.productSummary = '',
    required this.packing,
    required this.pickup,
    required this.delivery,
    required this.vehicle,
    required this.timing,
    required this.metrics,
  });

  bool isEffectivelyExpired(DateTime now) =>
      requestStatus == DeliveryRequestStatus.expired ||
      (requestStatus == DeliveryRequestStatus.pendingResponse &&
          timing.isExpiredAt(now));

  @override
  List<Object?> get props => [
        vendorOrderId,
        orderNumber,
        parentOrderId,
        vendorId,
        vendorName,
        orderStatus,
        shipmentId,
        shipmentStatus,
        requestStatus,
        canAccept,
        canReject,
        items,
        productSummary,
        packing,
        pickup,
        delivery,
        vehicle,
        timing,
        metrics,
      ];
}

class DeliveryRequestsFeedSnapshot extends Equatable {
  final List<DeliveryRequestEntity> pendingRequests;
  final List<DeliveryRequestEntity> acceptedAssignments;
  final List<DeliveryRequestEntity> rejectedRequests;
  final List<DeliveryRequestEntity> expiredRequests;
  final List<DeliveryRequestEntity> cancelledAssignments;
  final PartnerAvailabilityStatus partnerAvailability;
  final bool eligibleForNewRequests;
  final String? eligibilityBlockReason;
  final int activeCount;
  final bool rejectionReasonsSupported;
  final String? syncedAt;

  const DeliveryRequestsFeedSnapshot({
    this.pendingRequests = const [],
    this.acceptedAssignments = const [],
    this.rejectedRequests = const [],
    this.expiredRequests = const [],
    this.cancelledAssignments = const [],
    this.partnerAvailability = PartnerAvailabilityStatus.offline,
    this.eligibleForNewRequests = false,
    this.eligibilityBlockReason,
    this.activeCount = 0,
    this.rejectionReasonsSupported = false,
    this.syncedAt,
  });

  DeliveryRequestEntity? findById(String id) {
    final all = [
      ...pendingRequests,
      ...acceptedAssignments,
      ...rejectedRequests,
      ...expiredRequests,
      ...cancelledAssignments,
    ];
    for (final item in all) {
      if (item.vendorOrderId == id || item.orderNumber == id) {
        return item;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => [
        pendingRequests,
        acceptedAssignments,
        rejectedRequests,
        expiredRequests,
        cancelledAssignments,
        partnerAvailability,
        eligibleForNewRequests,
        eligibilityBlockReason,
        activeCount,
        rejectionReasonsSupported,
        syncedAt,
      ];
}
