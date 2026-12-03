import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../delivery_requests/data/models/delivery_request_models.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../domain/entities/pickup_entities.dart';

class PickupRemoteDataSource {
  static const int maxEvidenceBytes = 5 * 1024 * 1024;
  static const Set<String> allowedExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
    'pdf',
  };

  final ApiClient _apiClient;

  const PickupRemoteDataSource(this._apiClient);

  Future<List<DeliveryRequestEntity>> fetchActiveAssignments() async {
    try {
      final res =
          await _apiClient.dio.get<dynamic>(ApiEndpoints.activeAssignments);
      final map = _asMap(res.data);
      final rawList = map['data'];
      if (rawList is! List) return const [];
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(DeliveryRequestPayloadParser.parseItem)
          .toList();
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryRequestEntity> fetchAssignmentDetail(String id) async {
    try {
      final res = await _apiClient.dio
          .get<dynamic>(ApiEndpoints.deliveryRequestDetail(id));
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryRequestEntity> markArrivedAtPickup({
    required String orderNumber,
    required String vendorOrderId,
    double? lat,
    double? lng,
    String? note,
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.arrivePickupAssignment(orderNumber),
        data: {
          'vendorOrderId': vendorOrderId,
          if (lat != null) 'lat': lat,
          if (lng != null) 'lng': lng,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
      );
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<PickupEvidenceUploadResult> uploadPickupEvidence({
    required String orderNumber,
    required String vendorOrderId,
    required List<int> bytes,
    required String fileName,
  }) async {
    if (bytes.isEmpty) {
      throw const ValidationException('Selected evidence file is empty.');
    }
    if (bytes.length > maxEvidenceBytes) {
      throw const ValidationException(
        'Pickup evidence file must not exceed 5 MB.',
      );
    }
    final ext = fileName.split('.').last.toLowerCase();
    if (!allowedExtensions.contains(ext)) {
      throw const ValidationException(
        'Unsupported evidence format. Upload JPG, JPEG, PNG, WEBP, or PDF.',
      );
    }

    final form = FormData.fromMap({
      'vendorOrderId': vendorOrderId,
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });

    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.pickupEvidenceUpload(orderNumber),
        data: form,
      );
      final map = _asMap(res.data);
      final data = map['data'] is Map<String, dynamic>
          ? map['data'] as Map<String, dynamic>
          : map;
      return PickupEvidenceUploadResult(
        id: data['id']?.toString() ?? '',
        fileName: data['fileName']?.toString() ?? fileName,
        mimeType: data['mimeType']?.toString() ?? 'image/jpeg',
        fileSize: (data['fileSize'] as num?)?.toInt() ?? bytes.length,
        uploadedAt: data['uploadedAt']?.toString() ?? '',
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryRequestEntity> reportPickupIssue({
    required String orderNumber,
    required String vendorOrderId,
    required PickupIssueCategory category,
    required String description,
    List<String> evidenceIds = const [],
    String? idempotencyKey,
  }) async {
    if (description.trim().length < 5) {
      throw const ValidationException(
        'Please describe the discrepancy clearly (at least 5 characters).',
      );
    }
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.pickupIssueAssignment(orderNumber),
        data: {
          'vendorOrderId': vendorOrderId,
          'category': category.wireValue,
          'description': description.trim(),
          if (evidenceIds.isNotEmpty) 'evidenceIds': evidenceIds,
          if (idempotencyKey != null) 'idempotencyKey': idempotencyKey,
        },
      );
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryRequestEntity> confirmGoodsPickup({
    required String orderNumber,
    required String vendorOrderId,
    List<String> verifiedItemSkus = const [],
    bool packageCountVerified = true,
    String? note,
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.pickupAssignment(orderNumber),
        data: {
          'vendorOrderId': vendorOrderId,
          'verifiedItemSkus': verifiedItemSkus,
          'packageCountVerified': packageCountVerified,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
      );
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    throw const InvalidResponseException();
  }
}
