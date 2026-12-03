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
  final double? latitude;
  final double? longitude;
  final String? contactPerson;
  final String? contactPhone;
  final bool contactMasked;
  final String? instructions;
  final String? arrivedAtPickupAt;
  final String? pickedUpAt;

  const DeliveryPickupInfo({
    required this.warehouseId,
    required this.warehouseName,
    required this.area,
    required this.address,
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.latitude,
    this.longitude,
    this.contactPerson,
    this.contactPhone,
    this.contactMasked = true,
    this.instructions,
    this.arrivedAtPickupAt,
    this.pickedUpAt,
  });

  bool get hasValidCoordinates => latitude != null && longitude != null;

  @override
  List<Object?> get props => [
        warehouseId,
        warehouseName,
        area,
        address,
        city,
        state,
        pincode,
        latitude,
        longitude,
        contactPerson,
        contactPhone,
        contactMasked,
        instructions,
        arrivedAtPickupAt,
        pickedUpAt,
      ];
}

class PickupVerificationCapability extends Equatable {
  final bool otpRequired;
  final bool qrRequired;
  final bool geofenceConfigured;
  final int? geofenceRadiusMeters;
  final String note;

  const PickupVerificationCapability({
    this.otpRequired = false,
    this.qrRequired = false,
    this.geofenceConfigured = false,
    this.geofenceRadiusMeters,
    this.note =
        'Vendor pickup OTP and QR verification are not configured on backend.',
  });

  @override
  List<Object?> get props => [
        otpRequired,
        qrRequired,
        geofenceConfigured,
        geofenceRadiusMeters,
        note,
      ];
}

class PickupIssueSummary extends Equatable {
  final String ticketId;
  final String ticketNumber;
  final String category;
  final String description;
  final String status;
  final List<String> evidenceFileNames;
  final String? createdAt;

  const PickupIssueSummary({
    required this.ticketId,
    required this.ticketNumber,
    required this.category,
    required this.description,
    required this.status,
    this.evidenceFileNames = const [],
    this.createdAt,
  });

  @override
  List<Object?> get props => [
        ticketId,
        ticketNumber,
        category,
        description,
        status,
        evidenceFileNames,
        createdAt,
      ];
}

class DeliveryDestinationInfo extends Equatable {
  final String area;
  final String address;
  final String city;
  final String state;
  final String pincode;
  final double? latitude;
  final double? longitude;
  final String? contactName;
  final String? maskedPhone;
  final String? contactPhone;
  final String? instructions;
  final String? outForDeliveryAt;
  final String? deliveredAt;
  final String? recipientName;
  final String? proofOfDeliveryUrl;
  final bool hasSignature;

  const DeliveryDestinationInfo({
    required this.area,
    required this.address,
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.latitude,
    this.longitude,
    this.contactName,
    this.maskedPhone,
    this.contactPhone,
    this.instructions,
    this.outForDeliveryAt,
    this.deliveredAt,
    this.recipientName,
    this.proofOfDeliveryUrl,
    this.hasSignature = false,
  });

  bool get hasValidCoordinates => latitude != null && longitude != null;

  @override
  List<Object?> get props => [
        area,
        address,
        city,
        state,
        pincode,
        latitude,
        longitude,
        contactName,
        maskedPhone,
        contactPhone,
        instructions,
        outForDeliveryAt,
        deliveredAt,
        recipientName,
        proofOfDeliveryUrl,
        hasSignature,
      ];
}

class CustomerDeliveryVerificationCapability extends Equatable {
  final bool otpRequired;
  final bool otpVerified;
  final String? otpVerifiedAt;
  final int otpAttemptsUsed;
  final int otpMaxAttempts;
  final bool otpLocked;
  final bool qrSupported;
  final String qrNote;

  const CustomerDeliveryVerificationCapability({
    this.otpRequired = true,
    this.otpVerified = false,
    this.otpVerifiedAt,
    this.otpAttemptsUsed = 0,
    this.otpMaxAttempts = 5,
    this.otpLocked = false,
    this.qrSupported = false,
    this.qrNote =
        'Customer QR delivery verification is not configured on backend; 4-digit Site Handover OTP is used.',
  });

  @override
  List<Object?> get props => [
        otpRequired,
        otpVerified,
        otpVerifiedAt,
        otpAttemptsUsed,
        otpMaxAttempts,
        otpLocked,
        qrSupported,
        qrNote,
      ];
}

class PodCapabilities extends Equatable {
  final bool photoSupported;
  final bool photoRequired;
  final bool signatureSupported;
  final bool signatureRequired;
  final bool recipientNameRequired;

  const PodCapabilities({
    this.photoSupported = true,
    this.photoRequired = false,
    this.signatureSupported = true,
    this.signatureRequired = false,
    this.recipientNameRequired = true,
  });

  @override
  List<Object?> get props => [
        photoSupported,
        photoRequired,
        signatureSupported,
        signatureRequired,
        recipientNameRequired,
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

class PartnerLiveLocation extends Equatable {
  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final double? heading;
  final double? speedMps;
  final String? recordedAt;
  final String? serverReceivedAt;

  const PartnerLiveLocation({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.heading,
    this.speedMps,
    this.recordedAt,
    this.serverReceivedAt,
  });

  @override
  List<Object?> get props => [
        latitude,
        longitude,
        accuracyMeters,
        heading,
        speedMps,
        recordedAt,
        serverReceivedAt,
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
  final PickupVerificationCapability pickupVerification;
  final List<PickupIssueSummary> pickupIssues;
  final CustomerDeliveryVerificationCapability deliveryVerification;
  final PodCapabilities podCapabilities;
  final bool failedDeliverySupported;
  final List<PickupIssueSummary> deliveryIssues;
  final PartnerLiveLocation? liveLocation;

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
    this.pickupVerification = const PickupVerificationCapability(),
    this.pickupIssues = const [],
    this.deliveryVerification = const CustomerDeliveryVerificationCapability(),
    this.podCapabilities = const PodCapabilities(),
    this.failedDeliverySupported = true,
    this.deliveryIssues = const [],
    this.liveLocation,
  });

  bool isEffectivelyExpired(DateTime now) =>
      requestStatus == DeliveryRequestStatus.expired ||
      (requestStatus == DeliveryRequestStatus.pendingResponse &&
          timing.isExpiredAt(now));

  bool get isPickedUp {
    final s = (shipmentStatus ?? orderStatus).toUpperCase();
    return s == 'PICKED_UP' ||
        s == 'DISPATCHED' ||
        s == 'IN_TRANSIT' ||
        s == 'OUT_FOR_DELIVERY' ||
        s == 'DELIVERED' ||
        s == 'COMPLETED' ||
        s == 'FAILED_DELIVERY' ||
        s == 'FAILED_ATTEMPT';
  }

  bool get isOutForDelivery {
    final s = (shipmentStatus ?? orderStatus).toUpperCase();
    return s == 'OUT_FOR_DELIVERY' || s == 'DELIVERED' || s == 'COMPLETED';
  }

  bool get isDelivered {
    final s = (shipmentStatus ?? orderStatus).toUpperCase();
    return s == 'DELIVERED' || s == 'COMPLETED';
  }

  bool get isDeliveryFailed {
    final s = (shipmentStatus ?? orderStatus).toUpperCase();
    return s == 'FAILED_DELIVERY' || s == 'FAILED_ATTEMPT';
  }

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
        pickupVerification,
        pickupIssues,
        deliveryVerification,
        podCapabilities,
        failedDeliverySupported,
        deliveryIssues,
        liveLocation,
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
