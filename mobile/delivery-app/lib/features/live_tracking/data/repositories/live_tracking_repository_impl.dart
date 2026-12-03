import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../domain/entities/live_tracking_entities.dart';
import '../../domain/repositories/live_tracking_repository.dart';
import '../datasources/live_tracking_remote_datasource.dart';

class LiveTrackingRepositoryImpl implements LiveTrackingRepository {
  final LiveTrackingRemoteDataSource _remote;

  const LiveTrackingRepositoryImpl(this._remote);

  @override
  Future<ActiveLocationSessionSnapshot> fetchActiveTrackingSession() =>
      _remote.fetchActiveTrackingSession();

  @override
  Future<List<DeliveryRequestEntity>> fetchActiveAssignments() =>
      _remote.fetchActiveAssignments();

  @override
  Future<DeliveryRequestEntity> fetchAssignmentDetail(String id) =>
      _remote.fetchAssignmentDetail(id);

  @override
  Future<LocationPingAck> pushLocationUpdate({
    required LiveLocationFix fix,
    String? vendorOrderId,
    String? orderNumber,
  }) =>
      _remote.pushLocationUpdate(
        fix: fix,
        vendorOrderId: vendorOrderId,
        orderNumber: orderNumber,
      );

  @override
  Future<void> stopTracking({
    String? vendorOrderId,
    String? orderNumber,
    String? reason,
  }) =>
      _remote.stopTracking(
        vendorOrderId: vendorOrderId,
        orderNumber: orderNumber,
        reason: reason,
      );
}
