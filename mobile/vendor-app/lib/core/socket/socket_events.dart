/// Verified Socket.IO event names from `services/backend/api/src/modules/realtime/realtime-bus.ts`
/// and `apps/vendor-web/src/services/realtime.ts`.
abstract final class SocketEvents {
  // Gateway connection lifecycle
  static const String realtimeConnected = 'realtime:connected';
  static const String realtimeError = 'realtime:error';

  // Vendor Onboarding & KYC
  static const String vendorApplicationSubmitted =
      'vendor.application.submitted';
  static const String vendorApplicationApproved = 'vendor.application.approved';
  static const String vendorApplicationRejected = 'vendor.application.rejected';
  static const String vendorDocumentUploaded = 'vendor.document.uploaded';
  static const String vendorDocumentReviewed = 'vendor.document.reviewed';
  static const String vendorKycRequestCreated = 'vendor.kyc.request_created';

  // Product & Inventory
  static const String productSubmitted = 'product.submitted';
  static const String productApproved = 'product.approved';
  static const String productRejected = 'product.rejected';
  static const String productUpdated = 'product.updated';
  static const String productSuspended = 'product.suspended';
  static const String inventoryUpdated = 'inventory.updated';
  static const String warehouseUpdated = 'warehouse.updated';

  // Catalog, Taxonomy & Pricing
  static const String taxonomyDraftSaved = 'taxonomy.draft_saved';
  static const String taxonomyPublished = 'taxonomy.published';
  static const String navigationUpdated = 'navigation.updated';
  static const String categoryUpdated = 'category.updated';
  static const String childCategoryUpdated = 'childCategory.updated';
  static const String productTypeUpdated = 'productType.updated';
  static const String newLaunchesUpdated = 'newLaunches.updated';
  static const String contentPublished = 'content.published';
  static const String pricingUpdated = 'pricing.updated';
  static const String settingsUpdated = 'settings.updated';
  static const String serviceabilityUpdated = 'serviceability.updated';
  static const String filtersUpdated = 'filters.updated';

  // Orders & Fulfilment
  static const String orderCreated = 'order.created';
  static const String orderStatusUpdated = 'order.status.updated';
  static const String orderReadyForPickup = 'order.ready_for_pickup';
  static const String deliveryPartnerAssigned = 'delivery.partner.assigned';

  // Payments, Wallet, Settlements & Notifications
  static const String paymentStatusUpdated = 'payment.status.updated';
  static const String walletBalanceUpdated = 'wallet.balance.updated';
  static const String settlementStatusUpdated = 'settlement.status.updated';
  static const String notificationCreated = 'notification.created';
  static const String supportTicketUpdated = 'support.ticket.updated';

  /// All domain event names forwarded by [SocketService.events].
  static const List<String> allDomainEvents = <String>[
    vendorApplicationSubmitted,
    vendorApplicationApproved,
    vendorApplicationRejected,
    vendorDocumentUploaded,
    vendorDocumentReviewed,
    vendorKycRequestCreated,
    productSubmitted,
    productApproved,
    productRejected,
    productUpdated,
    productSuspended,
    inventoryUpdated,
    warehouseUpdated,
    taxonomyDraftSaved,
    taxonomyPublished,
    navigationUpdated,
    categoryUpdated,
    childCategoryUpdated,
    productTypeUpdated,
    newLaunchesUpdated,
    contentPublished,
    pricingUpdated,
    settingsUpdated,
    serviceabilityUpdated,
    filtersUpdated,
    orderCreated,
    orderStatusUpdated,
    orderReadyForPickup,
    deliveryPartnerAssigned,
    paymentStatusUpdated,
    walletBalanceUpdated,
    settlementStatusUpdated,
    notificationCreated,
    supportTicketUpdated,
  ];
}

/// Connection state of the `/realtime` Socket.IO channel.
enum SocketConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

/// Normalized realtime payload broadcast by [SocketService].
class SocketEventEnvelope {
  const SocketEventEnvelope({
    required this.eventName,
    required this.payload,
    required this.receivedAt,
    this.eventId,
  });

  final String eventName;
  final Map<String, dynamic> payload;
  final DateTime receivedAt;
  final String? eventId;
}
