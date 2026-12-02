import '../entities/delivery_request_entities.dart';

abstract class DeliveryRequestsRepository {
  Future<DeliveryRequestsFeedSnapshot> fetchRequests();

  Future<DeliveryRequestEntity> fetchRequestDetail(String id);

  Future<DeliveryRequestEntity> acceptRequest({
    required String orderNumber,
    required String vendorOrderId,
  });

  Future<DeliveryRequestEntity> rejectRequest({
    required String orderNumber,
    required String vendorOrderId,
    String? reason,
  });
}
