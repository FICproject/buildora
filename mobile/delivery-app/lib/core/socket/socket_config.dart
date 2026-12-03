import '../../app/config/app_config.dart';

/// Socket.IO `/realtime` configuration grounded in Phase 0 NestJS `RealtimeGateway` & `RealtimeBus` audit.
///
/// Verified existing server event names (`services/backend/api/src/modules/realtime/realtime-bus.ts`):
/// - `order.ready_for_pickup`
/// - `delivery.partner.assigned`
/// - `order.status.updated`
/// - `notification.created`
///
/// Planned Phase 6+ delivery-partner room events (pending NestJS extension):
/// - `delivery.request.created`, `delivery.request.claimed`, `delivery.request.expired`
/// - `kyc.status.updated`, `delivery.location.ping`
class SocketConfig {
  final String namespaceUrl;
  final String tenantId;
  final bool enableDebugLogs;

  const SocketConfig({
    required this.namespaceUrl,
    required this.tenantId,
    required this.enableDebugLogs,
  });

  factory SocketConfig.fromAppConfig(AppConfig config) {
    return SocketConfig(
      namespaceUrl: config.socketNamespaceUrl,
      tenantId: config.tenantId,
      enableDebugLogs: config.enableDebugLogs,
    );
  }

  // Verified existing backend Socket.IO event names
  static const String eventPing = 'ping';
  static const String eventPong = 'pong';
  static const String eventOrderReadyForPickup = 'order.ready_for_pickup';
  static const String eventDeliveryPartnerAssigned =
      'delivery.partner.assigned';
  static const String eventOrderStatusUpdated = 'order.status.updated';
  static const String eventNotificationCreated = 'notification.created';
  static const String eventSupportTicketUpdated = 'support.ticket.updated';
  static const String eventDeliveryAssignmentUpdated =
      'delivery.assignment.updated';
  static const String eventDeliveryRequestCancelled =
      'delivery.request.cancelled';
  static const String eventDeliveryRequestExpired = 'delivery.request.expired';
  static const String eventDeliveryRequestRejected =
      'delivery.request.rejected';
  static const String eventDeliveryLocationPing = 'delivery.location.ping';
  static const String eventDeliveryLocationUpdated =
      'delivery.location.updated';
  static const String eventDeliveryTrackingStopped =
      'delivery.tracking.stopped';
  static const String eventDeliveryPartnerKycUpdated =
      'delivery_partner.kyc.updated';
  static const String eventDeliveryPartnerAvailabilityUpdated =
      'delivery_partner.availability.updated';
}
