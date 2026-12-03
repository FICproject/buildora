import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../domain/entities/customer_delivery_entities.dart';
import '../../domain/repositories/customer_delivery_repository.dart';
import '../datasources/customer_delivery_remote_datasource.dart';

class CustomerDeliveryRepositoryImpl implements CustomerDeliveryRepository {
  final CustomerDeliveryRemoteDataSource _remote;

  const CustomerDeliveryRepositoryImpl(this._remote);

  @override
  Future<List<DeliveryRequestEntity>> fetchActiveAssignments() =>
      _remote.fetchActiveAssignments();

  @override
  Future<DeliveryRequestEntity> fetchAssignmentDetail(String id) =>
      _remote.fetchAssignmentDetail(id);

  @override
  Future<DeliveryRequestEntity> markOutForDelivery({
    required String orderNumber,
    required String vendorOrderId,
    String? location,
    String? note,
  }) =>
      _remote.markOutForDelivery(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
        location: location,
        note: note,
      );

  @override
  Future<DeliveryRequestEntity> verifyDeliveryOtp({
    required String orderNumber,
    required String vendorOrderId,
    required String otp,
  }) =>
      _remote.verifyDeliveryOtp(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
        otp: otp,
      );

  @override
  Future<PodEvidenceUploadResult> uploadPodEvidence({
    required String orderNumber,
    required String vendorOrderId,
    required List<int> bytes,
    required String fileName,
  }) =>
      _remote.uploadPodEvidence(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
        bytes: bytes,
        fileName: fileName,
      );

  @override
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
  }) =>
      _remote.confirmDelivery(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
        otp: otp,
        recipientName: recipientName,
        evidenceId: evidenceId,
        proofOfDeliveryUrl: proofOfDeliveryUrl,
        signatureDataUrl: signatureDataUrl,
        notes: notes,
        idempotencyKey: idempotencyKey,
      );

  @override
  Future<DeliveryRequestEntity> reportFailedDelivery({
    required String orderNumber,
    required String vendorOrderId,
    required FailedDeliveryCategory category,
    required String description,
    List<String> evidenceIds = const [],
    String? location,
    required String idempotencyKey,
  }) =>
      _remote.reportFailedDelivery(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
        category: category,
        description: description,
        evidenceIds: evidenceIds,
        location: location,
        idempotencyKey: idempotencyKey,
      );
}
