import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../entities/customer_delivery_entities.dart';

abstract class CustomerDeliveryRepository {
  Future<List<DeliveryRequestEntity>> fetchActiveAssignments();
  Future<DeliveryRequestEntity> fetchAssignmentDetail(String id);
  Future<DeliveryRequestEntity> markOutForDelivery({
    required String orderNumber,
    required String vendorOrderId,
    String? location,
    String? note,
  });
  Future<DeliveryRequestEntity> verifyDeliveryOtp({
    required String orderNumber,
    required String vendorOrderId,
    required String otp,
  });
  Future<PodEvidenceUploadResult> uploadPodEvidence({
    required String orderNumber,
    required String vendorOrderId,
    required List<int> bytes,
    required String fileName,
  });
  Future<DeliveryRequestEntity> confirmDelivery({
    required String orderNumber,
    required String vendorOrderId,
    String? otp,
    required String recipientName,
    String? evidenceId,
    String? proofOfDeliveryUrl,
    String? signatureDataUrl,
    String? notes,
    required String idempotencyKey,
  });
  Future<DeliveryRequestEntity> reportFailedDelivery({
    required String orderNumber,
    required String vendorOrderId,
    required FailedDeliveryCategory category,
    required String description,
    List<String> evidenceIds = const [],
    String? location,
    required String idempotencyKey,
  });
}
