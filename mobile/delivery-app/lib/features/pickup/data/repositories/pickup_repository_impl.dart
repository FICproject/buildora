import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../domain/entities/pickup_entities.dart';
import '../../domain/repositories/pickup_repository.dart';
import '../datasources/pickup_remote_datasource.dart';

class PickupRepositoryImpl implements PickupRepository {
  final PickupRemoteDataSource _remote;

  const PickupRepositoryImpl(this._remote);

  @override
  Future<List<DeliveryRequestEntity>> fetchActiveAssignments() =>
      _remote.fetchActiveAssignments();

  @override
  Future<DeliveryRequestEntity> fetchAssignmentDetail(String id) =>
      _remote.fetchAssignmentDetail(id);

  @override
  Future<DeliveryRequestEntity> markArrivedAtPickup({
    required String orderNumber,
    required String vendorOrderId,
    double? lat,
    double? lng,
    String? note,
  }) =>
      _remote.markArrivedAtPickup(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
        lat: lat,
        lng: lng,
        note: note,
      );

  @override
  Future<PickupEvidenceUploadResult> uploadPickupEvidence({
    required String orderNumber,
    required String vendorOrderId,
    required List<int> bytes,
    required String fileName,
  }) =>
      _remote.uploadPickupEvidence(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
        bytes: bytes,
        fileName: fileName,
      );

  @override
  Future<DeliveryRequestEntity> reportPickupIssue({
    required String orderNumber,
    required String vendorOrderId,
    required PickupIssueCategory category,
    required String description,
    List<String> evidenceIds = const [],
    String? idempotencyKey,
  }) =>
      _remote.reportPickupIssue(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
        category: category,
        description: description,
        evidenceIds: evidenceIds,
        idempotencyKey: idempotencyKey,
      );

  @override
  Future<DeliveryRequestEntity> confirmGoodsPickup({
    required String orderNumber,
    required String vendorOrderId,
    List<String> verifiedItemSkus = const [],
    bool packageCountVerified = true,
    String? note,
  }) =>
      _remote.confirmGoodsPickup(
        orderNumber: orderNumber,
        vendorOrderId: vendorOrderId,
        verifiedItemSkus: verifiedItemSkus,
        packageCountVerified: packageCountVerified,
        note: note,
      );
}
