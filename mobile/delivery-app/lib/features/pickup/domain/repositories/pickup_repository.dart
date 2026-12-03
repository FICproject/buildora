import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../entities/pickup_entities.dart';

abstract class PickupRepository {
  Future<List<DeliveryRequestEntity>> fetchActiveAssignments();

  Future<DeliveryRequestEntity> fetchAssignmentDetail(String id);

  Future<DeliveryRequestEntity> markArrivedAtPickup({
    required String orderNumber,
    required String vendorOrderId,
    double? lat,
    double? lng,
    String? note,
  });

  Future<PickupEvidenceUploadResult> uploadPickupEvidence({
    required String orderNumber,
    required String vendorOrderId,
    required List<int> bytes,
    required String fileName,
  });

  Future<DeliveryRequestEntity> reportPickupIssue({
    required String orderNumber,
    required String vendorOrderId,
    required PickupIssueCategory category,
    required String description,
    List<String> evidenceIds = const [],
    String? idempotencyKey,
  });

  Future<DeliveryRequestEntity> confirmGoodsPickup({
    required String orderNumber,
    required String vendorOrderId,
    List<String> verifiedItemSkus = const [],
    bool packageCountVerified = true,
    String? note,
  });
}
