import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../delivery_requests/data/models/delivery_request_models.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../domain/entities/customer_delivery_entities.dart';

class CustomerDeliveryRemoteDataSource {
  static const int maxEvidenceBytes = 5 * 1024 * 1024;
  static const Set<String> allowedExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
    'pdf',
  };

  final ApiClient _apiClient;

  const CustomerDeliveryRemoteDataSource(this._apiClient);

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

  Future<DeliveryRequestEntity> markOutForDelivery({
    required String orderNumber,
    required String vendorOrderId,
    String? location,
    String? note,
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.outForDeliveryAssignment(orderNumber),
        data: {
          'vendorOrderId': vendorOrderId,
          if (location != null && location.trim().isNotEmpty)
            'location': location.trim(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
      );
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryRequestEntity> verifyDeliveryOtp({
    required String orderNumber,
    required String vendorOrderId,
    required String otp,
  }) async {
    final cleanOtp = otp.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(cleanOtp)) {
      throw const ValidationException(
        'Enter the 4-digit Site Handover OTP shared by the customer.',
      );
    }
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.verifyDeliveryOtpAssignment(orderNumber),
        data: {
          'vendorOrderId': vendorOrderId,
          'otp': cleanOtp,
        },
      );
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<PodEvidenceUploadResult> uploadPodEvidence({
    required String orderNumber,
    required String vendorOrderId,
    required List<int> bytes,
    required String fileName,
  }) async {
    if (bytes.isEmpty) {
      throw const ValidationException('Selected POD evidence file is empty.');
    }
    if (bytes.length > maxEvidenceBytes) {
      throw const ValidationException(
        'POD evidence file must not exceed 5 MB.',
      );
    }
    final ext = fileName.split('.').last.toLowerCase();
    if (!allowedExtensions.contains(ext)) {
      throw const ValidationException(
        'Unsupported POD format. Upload JPG, JPEG, PNG, WEBP, or PDF.',
      );
    }

    final form = FormData.fromMap({
      'vendorOrderId': vendorOrderId,
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });

    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.podEvidenceUpload(orderNumber),
        data: form,
      );
      final map = _asMap(res.data);
      final data = map['data'] is Map<String, dynamic>
          ? map['data'] as Map<String, dynamic>
          : map;
      return PodEvidenceUploadResult(
        id: data['id']?.toString() ?? '',
        fileName: data['fileName']?.toString() ?? fileName,
        mimeType: data['mimeType']?.toString() ?? 'image/jpeg',
        fileSize: (data['fileSize'] as num?)?.toInt() ?? bytes.length,
        uploadedAt: data['uploadedAt']?.toString() ?? '',
        evidenceUrl: data['evidenceUrl']?.toString() ?? '',
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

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
  }) async {
    final cleanName = recipientName.trim();
    if (cleanName.isEmpty) {
      throw const ValidationException(
        'Recipient / Site Engineer name is required at handover.',
      );
    }
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.deliverAssignment(orderNumber),
        data: {
          'vendorOrderId': vendorOrderId,
          if (otp != null && otp.trim().isNotEmpty) 'otp': otp.trim(),
          'recipientName': cleanName,
          if (evidenceId != null && evidenceId.trim().isNotEmpty)
            'evidenceId': evidenceId.trim(),
          if (proofOfDeliveryUrl != null &&
              proofOfDeliveryUrl.trim().isNotEmpty)
            'proofOfDeliveryUrl': proofOfDeliveryUrl.trim(),
          if (signatureDataUrl != null && signatureDataUrl.trim().isNotEmpty)
            'signatureDataUrl': signatureDataUrl.trim(),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          'idempotencyKey': idempotencyKey,
        },
      );
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryRequestEntity> reportFailedDelivery({
    required String orderNumber,
    required String vendorOrderId,
    required FailedDeliveryCategory category,
    required String description,
    List<String> evidenceIds = const [],
    String? location,
    required String idempotencyKey,
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.failedDeliveryAssignment(orderNumber),
        data: {
          'vendorOrderId': vendorOrderId,
          'category': category.wireValue,
          'description': description.trim(),
          'evidenceIds': evidenceIds,
          if (location != null && location.trim().isNotEmpty)
            'location': location.trim(),
          'idempotencyKey': idempotencyKey,
        },
      );
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    throw const InvalidResponseException('Unexpected response payload format.');
  }
}
