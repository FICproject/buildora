import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../entities/live_tracking_entities.dart';

abstract class LiveTrackingRepository {
  Future<ActiveLocationSessionSnapshot> fetchActiveTrackingSession();
  Future<List<DeliveryRequestEntity>> fetchActiveAssignments();
  Future<DeliveryRequestEntity> fetchAssignmentDetail(String id);
  Future<LocationPingAck> pushLocationUpdate({
    required LiveLocationFix fix,
    String? vendorOrderId,
    String? orderNumber,
  });
  Future<void> stopTracking({
    String? vendorOrderId,
    String? orderNumber,
    String? reason,
  });
}
