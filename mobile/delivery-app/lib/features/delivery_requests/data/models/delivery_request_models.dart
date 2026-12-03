import '../../../../core/errors/app_exception.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';
import '../../domain/entities/delivery_request_entities.dart';

class DeliveryRequestPayloadParser {
  DeliveryRequestPayloadParser._();

  static DeliveryRequestsFeedSnapshot parseFeed(Map<String, dynamic> raw) {
    final data = _unwrapData(raw);
    final meta = _asMap(data['meta']);

    return DeliveryRequestsFeedSnapshot(
      pendingRequests: _dedupeList(_parseList(data['pendingRequests'])),
      acceptedAssignments: _dedupeList(_parseList(data['acceptedAssignments'])),
      rejectedRequests: _dedupeList(_parseList(data['rejectedRequests'])),
      expiredRequests: _dedupeList(_parseList(data['expiredRequests'])),
      cancelledAssignments:
          _dedupeList(_parseList(data['cancelledAssignments'])),
      partnerAvailability: PartnerAvailabilityStatus.fromWire(
        meta['partnerAvailability']?.toString(),
      ),
      eligibleForNewRequests: meta['eligibleForNewRequests'] == true,
      eligibilityBlockReason: meta['eligibilityBlockReason']?.toString(),
      activeCount: _toInt(meta['activeCount']) ?? 0,
      rejectionReasonsSupported: meta['rejectionReasonsSupported'] == true,
      syncedAt: meta['syncedAt']?.toString(),
    );
  }

  static DeliveryRequestEntity parseSingle(Map<String, dynamic> raw) {
    if (raw['request'] is Map<String, dynamic>) {
      return parseItem(raw['request'] as Map<String, dynamic>);
    }
    return parseItem(_unwrapData(raw));
  }

  static DeliveryRequestEntity parseItem(Map<String, dynamic> map) {
    final vendorOrderId = map['vendorOrderId']?.toString() ?? '';
    final orderNumber = map['orderNumber']?.toString() ?? '';
    if (vendorOrderId.isEmpty && orderNumber.isEmpty) {
      throw const InvalidResponseException(
        'Delivery request payload is missing required identifiers.',
      );
    }

    final packingMap = _asMap(map['packing']);
    final pickupMap = _asMap(map['pickup']);
    final deliveryMap = _asMap(map['delivery']);
    final vehicleMap = _asMap(map['vehicle']);
    final timingMap = _asMap(map['timing']);
    final metricsMap = _asMap(map['metrics']);
    final verifyMap = _asMap(map['pickupVerification']);
    final rawIssues = map['pickupIssues'];
    final deliveryVerifyMap = _asMap(map['deliveryVerification']);
    final podCapMap = _asMap(map['podCapabilities']);
    final rawDeliveryIssues = map['deliveryIssues'];

    final rawItems = map['items'];
    final items = rawItems is List
        ? rawItems.whereType<Map<String, dynamic>>().map((it) {
            return DeliveryRequestItem(
              productId: it['productId']?.toString() ?? '',
              sku: it['sku']?.toString() ?? '',
              name: it['name']?.toString() ?? 'Construction Material',
              brand: it['brand']?.toString(),
              unit: it['unit']?.toString() ?? 'Unit',
              quantity: _toInt(it['quantity']) ?? 1,
              variantName: it['variantName']?.toString(),
            );
          }).toList()
        : const <DeliveryRequestItem>[];

    return DeliveryRequestEntity(
      vendorOrderId: vendorOrderId,
      orderNumber: orderNumber,
      parentOrderId: map['parentOrderId']?.toString() ?? orderNumber,
      vendorId: map['vendorId']?.toString() ?? '',
      vendorName: map['vendorName']?.toString() ?? 'Verified Supplier',
      orderStatus: map['orderStatus']?.toString() ?? '',
      shipmentId: map['shipmentId']?.toString(),
      shipmentStatus: map['shipmentStatus']?.toString(),
      requestStatus:
          DeliveryRequestStatus.fromWire(map['requestStatus']?.toString()),
      canAccept: map['canAccept'] == true,
      canReject: map['canReject'] == true,
      items: items,
      productSummary: map['productSummary']?.toString() ?? '',
      packing: DeliveryPackingInfo(
        packageCount: _toInt(packingMap['packageCount']),
        bagCount: _toInt(packingMap['bagCount']),
        boxCount: _toInt(packingMap['boxCount']),
        bundleCount: _toInt(packingMap['bundleCount']),
        pieceCount: _toInt(packingMap['pieceCount']),
        palletCount: _toInt(packingMap['palletCount']),
        totalWeightKg: _toDouble(packingMap['totalWeightKg']),
        dimensions: packingMap['dimensions']?.toString(),
        fragileHandling: packingMap['fragileHandling'] == true,
        loadingRequirements: packingMap['loadingRequirements']?.toString(),
        notes: packingMap['notes']?.toString(),
      ),
      pickup: DeliveryPickupInfo(
        warehouseId: pickupMap['warehouseId']?.toString() ?? '',
        warehouseName:
            pickupMap['warehouseName']?.toString() ?? 'Vendor Pickup',
        area: pickupMap['area']?.toString() ?? '',
        address: pickupMap['address']?.toString() ?? '',
        city: pickupMap['city']?.toString() ?? '',
        state: pickupMap['state']?.toString() ?? '',
        pincode: pickupMap['pincode']?.toString() ?? '',
        latitude: _toDouble(pickupMap['latitude']),
        longitude: _toDouble(pickupMap['longitude']),
        contactPerson: pickupMap['contactPerson']?.toString(),
        contactPhone: pickupMap['contactPhone']?.toString(),
        contactMasked: pickupMap['contactMasked'] != false,
        instructions: pickupMap['instructions']?.toString(),
        arrivedAtPickupAt: pickupMap['arrivedAtPickupAt']?.toString(),
        pickedUpAt: pickupMap['pickedUpAt']?.toString(),
      ),
      delivery: DeliveryDestinationInfo(
        area: deliveryMap['area']?.toString() ?? 'Customer Site',
        address: deliveryMap['address']?.toString() ?? '',
        city: deliveryMap['city']?.toString() ?? '',
        state: deliveryMap['state']?.toString() ?? '',
        pincode: deliveryMap['pincode']?.toString() ?? '',
        latitude: _toDouble(deliveryMap['latitude']),
        longitude: _toDouble(deliveryMap['longitude']),
        contactName: deliveryMap['contactName']?.toString(),
        maskedPhone: deliveryMap['maskedPhone']?.toString(),
        contactPhone: deliveryMap['contactPhone']?.toString(),
        instructions: deliveryMap['instructions']?.toString(),
        outForDeliveryAt: deliveryMap['outForDeliveryAt']?.toString(),
        deliveredAt: deliveryMap['deliveredAt']?.toString(),
        recipientName: deliveryMap['recipientName']?.toString(),
        proofOfDeliveryUrl: deliveryMap['proofOfDeliveryUrl']?.toString(),
        hasSignature: deliveryMap['hasSignature'] == true,
      ),
      vehicle: DeliveryVehicleSuitability(
        requiredVehicleType:
            vehicleMap['requiredVehicleType']?.toString() ?? 'Pickup Vehicle',
        requiredMaxWeightKg: _toInt(vehicleMap['requiredMaxWeightKg']) ?? 0,
        suitabilityNote: vehicleMap['suitabilityNote']?.toString(),
        partnerVehicleType: vehicleMap['partnerVehicleType']?.toString(),
        partnerVehicleMaxWeightKg:
            _toInt(vehicleMap['partnerVehicleMaxWeightKg']),
        isCompatible: vehicleMap['isCompatible'] != false,
      ),
      timing: DeliveryRequestTiming(
        createdAt: timingMap['createdAt']?.toString(),
        readyForPickupAt: timingMap['readyForPickupAt']?.toString(),
        offeredAt: timingMap['offeredAt']?.toString(),
        expiresAt: timingMap['expiresAt']?.toString(),
        acceptedAt: timingMap['acceptedAt']?.toString(),
        rejectedAt: timingMap['rejectedAt']?.toString(),
        rejectionReason: timingMap['rejectionReason']?.toString(),
        cancelledAt: timingMap['cancelledAt']?.toString(),
        cancellationReason: timingMap['cancellationReason']?.toString(),
        estimatedDeliveryTime: timingMap['estimatedDeliveryTime']?.toString(),
      ),
      metrics: DeliveryRequestMetrics(
        distanceKm: _toDouble(metricsMap['distanceKm']),
        estimatedMinutes: _toInt(metricsMap['estimatedMinutes']),
        partnerEarning: _toDouble(metricsMap['partnerEarning']),
        partnerEarningConfigured:
            metricsMap['partnerEarningConfigured'] == true,
      ),
      pickupVerification: PickupVerificationCapability(
        otpRequired: verifyMap['otpRequired'] == true,
        qrRequired: verifyMap['qrRequired'] == true,
        geofenceConfigured: verifyMap['geofenceConfigured'] == true,
        geofenceRadiusMeters: _toInt(verifyMap['geofenceRadiusMeters']),
        note: verifyMap['note']?.toString() ??
            'Vendor pickup OTP and QR verification are not configured on backend.',
      ),
      pickupIssues: _parseIssues(rawIssues),
      deliveryVerification: CustomerDeliveryVerificationCapability(
        otpRequired: deliveryVerifyMap.isEmpty
            ? true
            : deliveryVerifyMap['otpRequired'] == true,
        otpVerified: deliveryVerifyMap['otpVerified'] == true,
        otpVerifiedAt: deliveryVerifyMap['otpVerifiedAt']?.toString(),
        otpAttemptsUsed: _toInt(deliveryVerifyMap['otpAttemptsUsed']) ?? 0,
        otpMaxAttempts: _toInt(deliveryVerifyMap['otpMaxAttempts']) ?? 5,
        otpLocked: deliveryVerifyMap['otpLocked'] == true,
        qrSupported: deliveryVerifyMap['qrSupported'] == true,
        qrNote: deliveryVerifyMap['qrNote']?.toString() ??
            'Customer QR delivery verification is not configured on backend; 4-digit Site Handover OTP is used.',
      ),
      podCapabilities: PodCapabilities(
        photoSupported: podCapMap['photoSupported'] != false,
        photoRequired: podCapMap['photoRequired'] == true,
        signatureSupported: podCapMap['signatureSupported'] != false,
        signatureRequired: podCapMap['signatureRequired'] == true,
        recipientNameRequired: podCapMap['recipientNameRequired'] != false,
      ),
      failedDeliverySupported: map['failedDeliverySupported'] != false,
      deliveryIssues: _parseIssues(rawDeliveryIssues),
      liveLocation: _parseLiveLocation(map['liveLocation']),
    );
  }

  static PartnerLiveLocation? _parseLiveLocation(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final lat = _toDouble(raw['latitude'] ?? raw['lat']);
    final lng = _toDouble(raw['longitude'] ?? raw['lng']);
    if (lat == null || lng == null) return null;
    return PartnerLiveLocation(
      latitude: lat,
      longitude: lng,
      accuracyMeters: _toDouble(raw['accuracyMeters']),
      heading: _toDouble(raw['heading']),
      speedMps: _toDouble(raw['speedMps']),
      recordedAt: raw['recordedAt']?.toString(),
      serverReceivedAt: raw['serverReceivedAt']?.toString(),
    );
  }

  static List<PickupIssueSummary> _parseIssues(dynamic raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map<String, dynamic>>().map((iss) {
      final rawNames = iss['evidenceFileNames'];
      return PickupIssueSummary(
        ticketId: iss['ticketId']?.toString() ?? '',
        ticketNumber: iss['ticketNumber']?.toString() ?? '',
        category: iss['category']?.toString() ?? '',
        description: iss['description']?.toString() ?? '',
        status: iss['status']?.toString() ?? 'OPEN',
        evidenceFileNames: rawNames is List
            ? rawNames.map((e) => e.toString()).toList()
            : const [],
        createdAt: iss['createdAt']?.toString(),
      );
    }).toList();
  }

  static List<DeliveryRequestEntity> _parseList(dynamic raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map<String, dynamic>>().map(parseItem).toList();
  }

  static List<DeliveryRequestEntity> _dedupeList(
    List<DeliveryRequestEntity> items,
  ) {
    final seen = <String>{};
    final out = <DeliveryRequestEntity>[];
    for (final item in items) {
      if (seen.add(item.vendorOrderId)) {
        out.add(item);
      }
    }
    return out;
  }

  static Map<String, dynamic> _unwrapData(Map<String, dynamic> raw) {
    final inner = raw['data'];
    if (inner is Map<String, dynamic>) return inner;
    return raw;
  }

  static Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    return const {};
  }

  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static double? _toDouble(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }
}
