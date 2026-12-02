import '../../domain/entities/delivery_request_entities.dart';
import '../../domain/repositories/delivery_requests_repository.dart';
import '../datasources/delivery_requests_remote_datasource.dart';

class DeliveryRequestsRepositoryImpl implements DeliveryRequestsRepository {
  final DeliveryRequestsRemoteDataSource _remote;

  const DeliveryRequestsRepositoryImpl(this._remote);

  @override
  Future<DeliveryRequestsFeedSnapshot> fetchRequests() =>
      _remote.fetchRequests();

  @override
  Future<DeliveryRequestEntity> fetchRequestDetail(String id) =>
      _remote.fetchRequestDetail(id);

  @override
  Future<DeliveryRequestEntity> acceptRequest({
    required String orderNumber,
    required String vendorOrderId,
  }) =>
      _remote.acceptRequest(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
      );

  @override
  Future<DeliveryRequestEntity> rejectRequest({
    required String orderNumber,
    required String vendorOrderId,
    String? reason,
  }) =>
      _remote.rejectRequest(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
        reason: reason,
      );
}
