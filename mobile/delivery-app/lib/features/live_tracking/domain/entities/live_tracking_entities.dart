import 'package:equatable/equatable.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';

enum GpsPermissionStatus {
  unknown,
  grantedForeground,
  grantedBackground,
  denied,
  deniedForever,
  serviceDisabled;

  bool get isGranted =>
      this == GpsPermissionStatus.grantedForeground ||
      this == GpsPermissionStatus.grantedBackground;

  bool get needsSettingsRedirect =>
      this == GpsPermissionStatus.deniedForever ||
      this == GpsPermissionStatus.serviceDisabled;
}

enum ActiveTrackingStage {
  none,
  toPickup,
  toCustomer,
  completed,
  failed,
  cancelled;

  static ActiveTrackingStage fromAssignment(DeliveryRequestEntity? a) {
    if (a == null) return ActiveTrackingStage.none;
    if (a.requestStatus == DeliveryRequestStatus.cancelled) {
      return ActiveTrackingStage.cancelled;
    }
    if (a.isDelivered) return ActiveTrackingStage.completed;
    if (a.isDeliveryFailed) return ActiveTrackingStage.failed;
    if (a.isPickedUp) return ActiveTrackingStage.toCustomer;
    return ActiveTrackingStage.toPickup;
  }

  bool get isTrackingEligible =>
      this == ActiveTrackingStage.toPickup ||
      this == ActiveTrackingStage.toCustomer;
}

class LiveLocationFix extends Equatable {
  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final double? heading;
  final double? speedMps;
  final DateTime recordedAt;

  const LiveLocationFix({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.heading,
    this.speedMps,
    required this.recordedAt,
  });

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      (latitude.abs() >= 0.0001 || longitude.abs() >= 0.0001);

  @override
  List<Object?> get props => [
        latitude,
        longitude,
        accuracyMeters,
        heading,
        speedMps,
        recordedAt,
      ];
}

class ActiveLocationSessionSnapshot extends Equatable {
  final bool trackingAuthorized;
  final String? reason;
  final String? vendorOrderId;
  final String? orderNumber;
  final String? shipmentId;
  final String? shipmentStatus;
  final PartnerLiveLocation? liveLocation;

  const ActiveLocationSessionSnapshot({
    this.trackingAuthorized = false,
    this.reason,
    this.vendorOrderId,
    this.orderNumber,
    this.shipmentId,
    this.shipmentStatus,
    this.liveLocation,
  });

  @override
  List<Object?> get props => [
        trackingAuthorized,
        reason,
        vendorOrderId,
        orderNumber,
        shipmentId,
        shipmentStatus,
        liveLocation,
      ];
}

class LocationPingAck extends Equatable {
  final bool accepted;
  final String? reason;
  final String? serverReceivedAt;

  const LocationPingAck({
    required this.accepted,
    this.reason,
    this.serverReceivedAt,
  });

  @override
  List<Object?> get props => [accepted, reason, serverReceivedAt];
}
