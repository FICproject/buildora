import 'package:equatable/equatable.dart';

enum DeliveryHistoryCategory {
  all,
  completed,
  cancelled,
  failed,
  rejected,
  expired;

  String get apiValue => switch (this) {
        DeliveryHistoryCategory.all => 'ALL',
        DeliveryHistoryCategory.completed => 'COMPLETED',
        DeliveryHistoryCategory.cancelled => 'CANCELLED',
        DeliveryHistoryCategory.failed => 'FAILED',
        DeliveryHistoryCategory.rejected => 'REJECTED',
        DeliveryHistoryCategory.expired => 'EXPIRED',
      };

  String get label => switch (this) {
        DeliveryHistoryCategory.all => 'All',
        DeliveryHistoryCategory.completed => 'Completed',
        DeliveryHistoryCategory.cancelled => 'Cancelled',
        DeliveryHistoryCategory.failed => 'Failed',
        DeliveryHistoryCategory.rejected => 'Rejected',
        DeliveryHistoryCategory.expired => 'Expired',
      };

  static DeliveryHistoryCategory fromApi(String? raw) {
    return switch ((raw ?? '').trim().toUpperCase()) {
      'COMPLETED' => DeliveryHistoryCategory.completed,
      'CANCELLED' => DeliveryHistoryCategory.cancelled,
      'FAILED' => DeliveryHistoryCategory.failed,
      'REJECTED' => DeliveryHistoryCategory.rejected,
      'EXPIRED' => DeliveryHistoryCategory.expired,
      _ => DeliveryHistoryCategory.all,
    };
  }
}

enum DeliveryHistorySort {
  newest,
  oldest;

  String get apiValue =>
      this == DeliveryHistorySort.oldest ? 'oldest' : 'newest';

  String get label =>
      this == DeliveryHistorySort.oldest ? 'Oldest First' : 'Newest First';
}

class HistoryCounts extends Equatable {
  final int all;
  final int completed;
  final int cancelled;
  final int failed;
  final int rejected;
  final int expired;

  const HistoryCounts({
    required this.all,
    required this.completed,
    required this.cancelled,
    required this.failed,
    required this.rejected,
    required this.expired,
  });

  int countFor(DeliveryHistoryCategory category) => switch (category) {
        DeliveryHistoryCategory.all => all,
        DeliveryHistoryCategory.completed => completed,
        DeliveryHistoryCategory.cancelled => cancelled,
        DeliveryHistoryCategory.failed => failed,
        DeliveryHistoryCategory.rejected => rejected,
        DeliveryHistoryCategory.expired => expired,
      };

  @override
  List<Object?> get props =>
      [all, completed, cancelled, failed, rejected, expired];
}

class HistoryPagination extends Equatable {
  final int page;
  final int limit;
  final int totalItems;
  final int totalPages;
  final bool hasNextPage;
  final bool hasPreviousPage;

  const HistoryPagination({
    required this.page,
    required this.limit,
    required this.totalItems,
    required this.totalPages,
    required this.hasNextPage,
    required this.hasPreviousPage,
  });

  @override
  List<Object?> get props =>
      [page, limit, totalItems, totalPages, hasNextPage, hasPreviousPage];
}

class HistoryPickupSummary extends Equatable {
  final String? warehouseId;
  final String warehouseName;
  final String area;
  final String address;
  final double? latitude;
  final double? longitude;
  final DateTime? arrivedAtPickupAt;
  final DateTime? pickedUpAt;

  const HistoryPickupSummary({
    this.warehouseId,
    required this.warehouseName,
    required this.area,
    required this.address,
    this.latitude,
    this.longitude,
    this.arrivedAtPickupAt,
    this.pickedUpAt,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  @override
  List<Object?> get props => [
        warehouseId,
        warehouseName,
        area,
        address,
        latitude,
        longitude,
        arrivedAtPickupAt,
        pickedUpAt,
      ];
}

class HistoryDeliverySummary extends Equatable {
  final String area;
  final String address;
  final double? latitude;
  final double? longitude;
  final String? recipientName;
  final String? maskedPhone;
  final DateTime? outForDeliveryAt;
  final DateTime? deliveredAt;

  const HistoryDeliverySummary({
    required this.area,
    required this.address,
    this.latitude,
    this.longitude,
    this.recipientName,
    this.maskedPhone,
    this.outForDeliveryAt,
    this.deliveredAt,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  @override
  List<Object?> get props => [
        area,
        address,
        latitude,
        longitude,
        recipientName,
        maskedPhone,
        outForDeliveryAt,
        deliveredAt,
      ];
}

class HistoryPodSummary extends Equatable {
  final bool otpRequired;
  final bool otpVerified;
  final DateTime? otpVerifiedAt;
  final String? proofOfDeliveryUrl;
  final bool hasSignature;
  final String? deliveryRemarks;

  const HistoryPodSummary({
    required this.otpRequired,
    required this.otpVerified,
    this.otpVerifiedAt,
    this.proofOfDeliveryUrl,
    required this.hasSignature,
    this.deliveryRemarks,
  });

  @override
  List<Object?> get props => [
        otpRequired,
        otpVerified,
        otpVerifiedAt,
        proofOfDeliveryUrl,
        hasSignature,
        deliveryRemarks,
      ];
}

class HistoryCancellationInfo extends Equatable {
  final String cancelledBy;
  final String cancelledByLabel;
  final String reason;
  final DateTime? cancelledAt;

  const HistoryCancellationInfo({
    required this.cancelledBy,
    required this.cancelledByLabel,
    required this.reason,
    this.cancelledAt,
  });

  @override
  List<Object?> get props =>
      [cancelledBy, cancelledByLabel, reason, cancelledAt];
}

class HistoryFailureInfo extends Equatable {
  final String? category;
  final String categoryLabel;
  final String reason;
  final DateTime? failedAt;
  final String? ticketNumber;
  final int attachmentsCount;

  const HistoryFailureInfo({
    this.category,
    required this.categoryLabel,
    required this.reason,
    this.failedAt,
    this.ticketNumber,
    required this.attachmentsCount,
  });

  @override
  List<Object?> get props => [
        category,
        categoryLabel,
        reason,
        failedAt,
        ticketNumber,
        attachmentsCount,
      ];
}

class HistoryRejectionInfo extends Equatable {
  final DateTime? rejectedAt;
  final String reason;

  const HistoryRejectionInfo({
    this.rejectedAt,
    required this.reason,
  });

  @override
  List<Object?> get props => [rejectedAt, reason];
}

class HistoryExpiryInfo extends Equatable {
  final DateTime? offeredAt;
  final DateTime? expiresAt;
  final DateTime? expiredAt;

  const HistoryExpiryInfo({
    this.offeredAt,
    this.expiresAt,
    this.expiredAt,
  });

  @override
  List<Object?> get props => [offeredAt, expiresAt, expiredAt];
}

class HistoryMetricsInfo extends Equatable {
  final double? distanceKm;
  final int? estimatedMinutes;
  final double? partnerEarning;
  final bool partnerEarningConfigured;
  final String? unavailableReason;

  const HistoryMetricsInfo({
    this.distanceKm,
    this.estimatedMinutes,
    this.partnerEarning,
    required this.partnerEarningConfigured,
    this.unavailableReason,
  });

  @override
  List<Object?> get props => [
        distanceKm,
        estimatedMinutes,
        partnerEarning,
        partnerEarningConfigured,
        unavailableReason,
      ];
}

class HistoryLineItem extends Equatable {
  final String productId;
  final String sku;
  final String name;
  final String? brand;
  final String unit;
  final int quantity;
  final String? variantName;

  const HistoryLineItem({
    required this.productId,
    required this.sku,
    required this.name,
    this.brand,
    required this.unit,
    required this.quantity,
    this.variantName,
  });

  @override
  List<Object?> get props =>
      [productId, sku, name, brand, unit, quantity, variantName];
}

class HistoryPackingInfo extends Equatable {
  final int packageCount;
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

  const HistoryPackingInfo({
    required this.packageCount,
    this.bagCount,
    this.boxCount,
    this.bundleCount,
    this.pieceCount,
    this.palletCount,
    this.totalWeightKg,
    this.dimensions,
    required this.fragileHandling,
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

class HistoryTimelineEntry extends Equatable {
  final String status;
  final String title;
  final String? description;
  final String? location;
  final DateTime timestamp;
  final String? actorName;
  final String? actorRole;

  const HistoryTimelineEntry({
    required this.status,
    required this.title,
    this.description,
    this.location,
    required this.timestamp,
    this.actorName,
    this.actorRole,
  });

  @override
  List<Object?> get props => [
        status,
        title,
        description,
        location,
        timestamp,
        actorName,
        actorRole,
      ];
}

class HistoryTicketSummary extends Equatable {
  final String id;
  final String ticketNumber;
  final String category;
  final String? deliveryIssueCategory;
  final String subject;
  final String description;
  final String status;
  final DateTime? createdAt;

  const HistoryTicketSummary({
    required this.id,
    required this.ticketNumber,
    required this.category,
    this.deliveryIssueCategory,
    required this.subject,
    required this.description,
    required this.status,
    this.createdAt,
  });

  @override
  List<Object?> get props => [
        id,
        ticketNumber,
        category,
        deliveryIssueCategory,
        subject,
        description,
        status,
        createdAt,
      ];
}

class HistoryPickupIssueSummary extends Equatable {
  final String id;
  final String ticketNumber;
  final String category;
  final String description;
  final String status;
  final DateTime? createdAt;

  const HistoryPickupIssueSummary({
    required this.id,
    required this.ticketNumber,
    required this.category,
    required this.description,
    required this.status,
    this.createdAt,
  });

  @override
  List<Object?> get props =>
      [id, ticketNumber, category, description, status, createdAt];
}

class DeliveryHistoryItem extends Equatable {
  final String id;
  final String vendorOrderId;
  final String? shipmentId;
  final String orderNumber;
  final String parentOrderId;
  final String vendorId;
  final String vendorName;
  final DeliveryHistoryCategory historyCategory;
  final String orderStatus;
  final String? shipmentStatus;
  final DateTime? eventTimestamp;
  final bool isReadOnly;
  final bool isMultiVendorSplit;
  final String? splitLabel;
  final String productSummary;
  final int itemCount;
  final int totalQuantity;
  final int packageCount;
  final double? totalWeightKg;
  final HistoryPickupSummary pickup;
  final HistoryDeliverySummary delivery;
  final HistoryPodSummary? pod;
  final HistoryCancellationInfo? cancellation;
  final HistoryFailureInfo? failure;
  final HistoryRejectionInfo? rejection;
  final HistoryExpiryInfo? expiry;
  final HistoryMetricsInfo metrics;

  // Detail-only fields (empty/null on summary feed unless fetched from detail endpoint)
  final List<HistoryLineItem> items;
  final HistoryPackingInfo? packing;
  final List<HistoryTimelineEntry> timeline;
  final List<HistoryPickupIssueSummary> pickupIssues;
  final List<HistoryTicketSummary> tickets;

  const DeliveryHistoryItem({
    required this.id,
    required this.vendorOrderId,
    this.shipmentId,
    required this.orderNumber,
    required this.parentOrderId,
    required this.vendorId,
    required this.vendorName,
    required this.historyCategory,
    required this.orderStatus,
    this.shipmentStatus,
    this.eventTimestamp,
    this.isReadOnly = true,
    required this.isMultiVendorSplit,
    this.splitLabel,
    required this.productSummary,
    required this.itemCount,
    required this.totalQuantity,
    required this.packageCount,
    this.totalWeightKg,
    required this.pickup,
    required this.delivery,
    this.pod,
    this.cancellation,
    this.failure,
    this.rejection,
    this.expiry,
    required this.metrics,
    this.items = const [],
    this.packing,
    this.timeline = const [],
    this.pickupIssues = const [],
    this.tickets = const [],
  });

  String? get primaryReason {
    return failure?.reason ??
        cancellation?.reason ??
        rejection?.reason ??
        (historyCategory == DeliveryHistoryCategory.expired
            ? 'Offer acceptance window elapsed before pickup.'
            : null);
  }

  @override
  List<Object?> get props => [
        id,
        vendorOrderId,
        shipmentId,
        orderNumber,
        parentOrderId,
        vendorId,
        vendorName,
        historyCategory,
        orderStatus,
        shipmentStatus,
        eventTimestamp,
        isReadOnly,
        isMultiVendorSplit,
        splitLabel,
        productSummary,
        itemCount,
        totalQuantity,
        packageCount,
        totalWeightKg,
        pickup,
        delivery,
        pod,
        cancellation,
        failure,
        rejection,
        expiry,
        metrics,
        items,
        packing,
        timeline,
        pickupIssues,
        tickets,
      ];
}

class DeliveryHistoryFeedSnapshot extends Equatable {
  final List<DeliveryHistoryItem> items;
  final HistoryCounts counts;
  final HistoryPagination pagination;
  final bool earningsConfigured;
  final bool distanceConfigured;
  final DateTime? syncedAt;

  const DeliveryHistoryFeedSnapshot({
    required this.items,
    required this.counts,
    required this.pagination,
    required this.earningsConfigured,
    required this.distanceConfigured,
    this.syncedAt,
  });

  @override
  List<Object?> get props => [
        items,
        counts,
        pagination,
        earningsConfigured,
        distanceConfigured,
        syncedAt,
      ];
}

class DeliveryHistoryQueryParams extends Equatable {
  final DeliveryHistoryCategory status;
  final String search;
  final DateTime? fromDate;
  final DateTime? toDate;
  final DeliveryHistorySort sort;
  final int page;
  final int limit;

  const DeliveryHistoryQueryParams({
    this.status = DeliveryHistoryCategory.all,
    this.search = '',
    this.fromDate,
    this.toDate,
    this.sort = DeliveryHistorySort.newest,
    this.page = 1,
    this.limit = 15,
  });

  bool get hasActiveFilters =>
      status != DeliveryHistoryCategory.all ||
      search.trim().isNotEmpty ||
      fromDate != null ||
      toDate != null ||
      sort != DeliveryHistorySort.newest;

  DeliveryHistoryQueryParams copyWith({
    DeliveryHistoryCategory? status,
    String? search,
    DateTime? fromDate,
    bool clearFromDate = false,
    DateTime? toDate,
    bool clearToDate = false,
    DeliveryHistorySort? sort,
    int? page,
    int? limit,
  }) {
    return DeliveryHistoryQueryParams(
      status: status ?? this.status,
      search: search ?? this.search,
      fromDate: clearFromDate ? null : (fromDate ?? this.fromDate),
      toDate: clearToDate ? null : (toDate ?? this.toDate),
      sort: sort ?? this.sort,
      page: page ?? this.page,
      limit: limit ?? this.limit,
    );
  }

  @override
  List<Object?> get props =>
      [status, search, fromDate, toDate, sort, page, limit];
}
