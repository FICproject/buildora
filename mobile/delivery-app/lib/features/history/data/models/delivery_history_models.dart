import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/delivery_history_entities.dart';

class DeliveryHistoryPayloadParser {
  DeliveryHistoryPayloadParser._();

  static DeliveryHistoryFeedSnapshot parseFeed(Map<String, dynamic> raw) {
    final itemsRaw = raw['items'];
    final items = itemsRaw is List
        ? itemsRaw
            .whereType<Map>()
            .map((e) => parseItem(Map<String, dynamic>.from(e)))
            .toList()
        : const <DeliveryHistoryItem>[];

    final countsMap = _asMap(raw['counts']);
    final paginationMap = _asMap(raw['pagination']);
    final metaMap = _asMap(raw['meta']);

    return DeliveryHistoryFeedSnapshot(
      items: items,
      counts: HistoryCounts(
        all: _asInt(countsMap['all']) ?? items.length,
        completed: _asInt(countsMap['completed']) ?? 0,
        cancelled: _asInt(countsMap['cancelled']) ?? 0,
        failed: _asInt(countsMap['failed']) ?? 0,
        rejected: _asInt(countsMap['rejected']) ?? 0,
        expired: _asInt(countsMap['expired']) ?? 0,
      ),
      pagination: HistoryPagination(
        page: _asInt(paginationMap['page']) ?? 1,
        limit: _asInt(paginationMap['limit']) ?? 15,
        totalItems: _asInt(paginationMap['totalItems']) ?? items.length,
        totalPages:
            _asInt(paginationMap['totalPages']) ?? (items.isEmpty ? 0 : 1),
        hasNextPage: paginationMap['hasNextPage'] == true,
        hasPreviousPage: paginationMap['hasPreviousPage'] == true,
      ),
      earningsConfigured: metaMap['earningsConfigured'] == true,
      distanceConfigured: metaMap['distanceConfigured'] == true,
      syncedAt: _asDateTime(metaMap['syncedAt']),
    );
  }

  static DeliveryHistoryItem parseDetailResponse(Map<String, dynamic> raw) {
    final data = raw['data'];
    if (data is Map) {
      return parseItem(Map<String, dynamic>.from(data));
    }
    throw const InvalidResponseException(
      'Malformed delivery history detail response from backend.',
    );
  }

  static DeliveryHistoryItem parseItem(Map<String, dynamic> map) {
    final pickupMap = _asMap(map['pickup']);
    final deliveryMap = _asMap(map['delivery']);
    final podRaw = map['pod'];
    final podMap = podRaw is Map ? _asMap(podRaw) : null;
    final cancelRaw = map['cancellation'];
    final cancelMap = cancelRaw is Map ? _asMap(cancelRaw) : null;
    final failRaw = map['failure'];
    final failMap = failRaw is Map ? _asMap(failRaw) : null;
    final rejRaw = map['rejection'];
    final rejMap = rejRaw is Map ? _asMap(rejRaw) : null;
    final expRaw = map['expiry'];
    final expMap = expRaw is Map ? _asMap(expRaw) : null;
    final metricsMap = _asMap(map['metrics']);
    final packingRaw = map['packing'];
    final packingMap = packingRaw is Map ? _asMap(packingRaw) : null;

    final itemsRaw = map['items'];
    final items = itemsRaw is List
        ? itemsRaw
            .whereType<Map>()
            .map((e) => _parseLineItem(Map<String, dynamic>.from(e)))
            .toList()
        : const <HistoryLineItem>[];

    final timelineRaw = map['timeline'];
    final timeline = timelineRaw is List
        ? timelineRaw
            .whereType<Map>()
            .map((e) => _parseTimelineEntry(Map<String, dynamic>.from(e)))
            .whereType<HistoryTimelineEntry>()
            .toList()
        : const <HistoryTimelineEntry>[];

    final issuesRaw = map['pickupIssues'];
    final pickupIssues = issuesRaw is List
        ? issuesRaw
            .whereType<Map>()
            .map((e) => _parsePickupIssue(Map<String, dynamic>.from(e)))
            .toList()
        : const <HistoryPickupIssueSummary>[];

    final ticketsRaw = map['tickets'];
    final tickets = ticketsRaw is List
        ? ticketsRaw
            .whereType<Map>()
            .map((e) => _parseTicket(Map<String, dynamic>.from(e)))
            .toList()
        : const <HistoryTicketSummary>[];

    final voId = _asString(map['vendorOrderId']) ?? _asString(map['id']) ?? '';
    return DeliveryHistoryItem(
      id: _asString(map['id']) ?? voId,
      vendorOrderId: voId,
      shipmentId: _asString(map['shipmentId']),
      orderNumber: _asString(map['orderNumber']) ?? voId,
      parentOrderId: _asString(map['parentOrderId']) ?? '',
      vendorId: _asString(map['vendorId']) ?? '',
      vendorName: _asString(map['vendorName']) ?? 'Verified Supplier',
      historyCategory:
          DeliveryHistoryCategory.fromApi(_asString(map['historyCategory'])),
      orderStatus: _asString(map['orderStatus']) ?? 'UNKNOWN',
      shipmentStatus: _asString(map['shipmentStatus']),
      eventTimestamp: _asDateTime(map['eventTimestamp']),
      isReadOnly: map['isReadOnly'] != false,
      isMultiVendorSplit: map['isMultiVendorSplit'] == true,
      splitLabel: _asString(map['splitLabel']),
      productSummary: _asString(map['productSummary']) ?? 'Dispatch Assignment',
      itemCount: _asInt(map['itemCount']) ?? items.length,
      totalQuantity: _asInt(map['totalQuantity']) ?? 0,
      packageCount: _asInt(map['packageCount']) ?? 0,
      totalWeightKg: _asDouble(map['totalWeightKg']),
      pickup: HistoryPickupSummary(
        warehouseId: _asString(pickupMap['warehouseId']),
        warehouseName:
            _asString(pickupMap['warehouseName']) ?? 'Vendor Warehouse',
        area: _asString(pickupMap['area']) ?? 'Pickup Location',
        address: _asString(pickupMap['address']) ?? 'Pickup Location',
        latitude: _asDouble(pickupMap['latitude']),
        longitude: _asDouble(pickupMap['longitude']),
        arrivedAtPickupAt: _asDateTime(pickupMap['arrivedAtPickupAt']),
        pickedUpAt: _asDateTime(pickupMap['pickedUpAt']),
      ),
      delivery: HistoryDeliverySummary(
        area: _asString(deliveryMap['area']) ?? 'Customer Site',
        address: _asString(deliveryMap['address']) ?? 'Customer Site',
        latitude: _asDouble(deliveryMap['latitude']),
        longitude: _asDouble(deliveryMap['longitude']),
        recipientName: _asString(deliveryMap['recipientName']),
        maskedPhone: _asString(deliveryMap['maskedPhone']),
        outForDeliveryAt: _asDateTime(deliveryMap['outForDeliveryAt']),
        deliveredAt: _asDateTime(deliveryMap['deliveredAt']),
      ),
      pod: podMap == null
          ? null
          : HistoryPodSummary(
              otpRequired: podMap['otpRequired'] == true,
              otpVerified: podMap['otpVerified'] == true,
              otpVerifiedAt: _asDateTime(podMap['otpVerifiedAt']),
              proofOfDeliveryUrl: _asString(podMap['proofOfDeliveryUrl']),
              hasSignature: podMap['hasSignature'] == true,
              deliveryRemarks: _asString(podMap['deliveryRemarks']),
            ),
      cancellation: cancelMap == null
          ? null
          : HistoryCancellationInfo(
              cancelledBy: _asString(cancelMap['cancelledBy']) ?? 'SYSTEM',
              cancelledByLabel:
                  _asString(cancelMap['cancelledByLabel']) ?? 'System',
              reason: _asString(cancelMap['reason']) ??
                  'Order cancelled prior to delivery.',
              cancelledAt: _asDateTime(cancelMap['cancelledAt']),
            ),
      failure: failMap == null
          ? null
          : HistoryFailureInfo(
              category: _asString(failMap['category']),
              categoryLabel:
                  _asString(failMap['categoryLabel']) ?? 'Delivery Exception',
              reason: _asString(failMap['reason']) ??
                  'Delivery attempt could not be completed.',
              failedAt: _asDateTime(failMap['failedAt']),
              ticketNumber: _asString(failMap['ticketNumber']),
              attachmentsCount: _asInt(failMap['attachmentsCount']) ?? 0,
            ),
      rejection: rejMap == null
          ? null
          : HistoryRejectionInfo(
              rejectedAt: _asDateTime(rejMap['rejectedAt']),
              reason:
                  _asString(rejMap['reason']) ?? 'Partner declined request.',
            ),
      expiry: expMap == null
          ? null
          : HistoryExpiryInfo(
              offeredAt: _asDateTime(expMap['offeredAt']),
              expiresAt: _asDateTime(expMap['expiresAt']),
              expiredAt: _asDateTime(expMap['expiredAt']),
            ),
      metrics: HistoryMetricsInfo(
        distanceKm: _asDouble(metricsMap['distanceKm']),
        estimatedMinutes: _asInt(metricsMap['estimatedMinutes']),
        partnerEarning: _asDouble(metricsMap['partnerEarning']),
        partnerEarningConfigured:
            metricsMap['partnerEarningConfigured'] == true,
        unavailableReason: _asString(metricsMap['unavailableReason']),
      ),
      items: items,
      packing: packingMap == null
          ? null
          : HistoryPackingInfo(
              packageCount: _asInt(packingMap['packageCount']) ?? 0,
              bagCount: _asInt(packingMap['bagCount']),
              boxCount: _asInt(packingMap['boxCount']),
              bundleCount: _asInt(packingMap['bundleCount']),
              pieceCount: _asInt(packingMap['pieceCount']),
              palletCount: _asInt(packingMap['palletCount']),
              totalWeightKg: _asDouble(packingMap['totalWeightKg']),
              dimensions: _asString(packingMap['dimensions']),
              fragileHandling: packingMap['fragileHandling'] == true,
              loadingRequirements: _asString(packingMap['loadingRequirements']),
              notes: _asString(packingMap['notes']),
            ),
      timeline: timeline,
      pickupIssues: pickupIssues,
      tickets: tickets,
    );
  }

  static HistoryLineItem _parseLineItem(Map<String, dynamic> map) {
    return HistoryLineItem(
      productId: _asString(map['productId']) ?? '',
      sku: _asString(map['sku']) ?? '',
      name: _asString(map['name']) ?? 'Material',
      brand: _asString(map['brand']),
      unit: _asString(map['unit']) ?? 'Unit',
      quantity: _asInt(map['quantity']) ?? 1,
      variantName: _asString(map['variantName']),
    );
  }

  static HistoryTimelineEntry? _parseTimelineEntry(Map<String, dynamic> map) {
    final ts = _asDateTime(map['timestamp']);
    if (ts == null) return null;
    return HistoryTimelineEntry(
      status: _asString(map['status']) ?? 'EVENT',
      title: _asString(map['title']) ?? 'Status Update',
      description: _asString(map['description']),
      location: _asString(map['location']),
      timestamp: ts,
      actorName: _asString(map['actorName']),
      actorRole: _asString(map['actorRole']),
    );
  }

  static HistoryPickupIssueSummary _parsePickupIssue(Map<String, dynamic> map) {
    return HistoryPickupIssueSummary(
      id: _asString(map['id']) ?? '',
      ticketNumber: _asString(map['ticketNumber']) ?? '',
      category: _asString(map['category']) ?? 'PICKUP_ISSUE',
      description: _asString(map['description']) ?? '',
      status: _asString(map['status']) ?? 'OPEN',
      createdAt: _asDateTime(map['createdAt']),
    );
  }

  static HistoryTicketSummary _parseTicket(Map<String, dynamic> map) {
    return HistoryTicketSummary(
      id: _asString(map['id']) ?? '',
      ticketNumber: _asString(map['ticketNumber']) ?? '',
      category: _asString(map['category']) ?? 'DELIVERY',
      deliveryIssueCategory: _asString(map['deliveryIssueCategory']),
      subject: _asString(map['subject']) ?? '',
      description: _asString(map['description']) ?? '',
      status: _asString(map['status']) ?? 'OPEN',
      createdAt: _asDateTime(map['createdAt']),
    );
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  static String? _asString(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty ? null : s;
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static double? _asDouble(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static DateTime? _asDateTime(dynamic value) {
    final raw = _asString(value);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }
}
