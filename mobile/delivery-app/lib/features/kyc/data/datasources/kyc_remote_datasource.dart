import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../domain/entities/kyc_entities.dart';
import '../../domain/repositories/kyc_repository.dart';
import '../models/kyc_models.dart';

class KycRemoteDataSource {
  final ApiClient _apiClient;

  const KycRemoteDataSource(this._apiClient);

  Future<KycStatusSnapshot> fetchKycStatus() async {
    try {
      final res = await _apiClient.dio.get<dynamic>(ApiEndpoints.kycStatus);
      return KycPayloadParser.parseStatusSnapshot(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<KycRequirementsConfig> fetchRequirements() async {
    try {
      final res =
          await _apiClient.dio.get<dynamic>(ApiEndpoints.kycRequirements);
      final map = _asMap(res.data);
      final data = map['data'];
      if (data is Map<String, dynamic>) {
        return KycPayloadParser.parseRequirements(data);
      }
      throw const UnknownAppException('Invalid KYC requirements payload.');
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<KycStatusSnapshot> saveOrSubmitOnboarding(
    OnboardingUpsertPayload payload,
  ) async {
    try {
      final res = await _apiClient.dio.put<dynamic>(
        ApiEndpoints.onboarding,
        data: payload.toJson(),
      );
      return KycPayloadParser.parseStatusSnapshot(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<KycStatusSnapshot> uploadDocument({
    required String docType,
    required PickedDocumentFile file,
    String? docNumber,
    String? requestId,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final formData = FormData.fromMap({
        'docType': docType,
        if (docNumber != null && docNumber.trim().isNotEmpty)
          'docNumber': docNumber.trim(),
        if (requestId != null && requestId.trim().isNotEmpty)
          'requestId': requestId.trim(),
        'file': MultipartFile.fromBytes(
          file.bytes,
          filename: file.fileName,
          contentType: DioMediaType.parse(file.mimeType),
        ),
      });

      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.kycUpload,
        data: formData,
        onSendProgress: onProgress == null
            ? null
            : (sent, total) {
                if (total > 0) {
                  onProgress((sent / total).clamp(0.0, 1.0));
                }
              },
      );
      return KycPayloadParser.parseStatusSnapshot(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<KycStatusSnapshot> deleteDraftDocument(String docId) async {
    try {
      final res = await _apiClient.dio
          .delete<dynamic>(ApiEndpoints.kycDeleteDocument(docId));
      return KycPayloadParser.parseStatusSnapshot(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<Uint8List> fetchPrivateDocumentBytes(String downloadPath) async {
    try {
      final res = await _apiClient.dio.get<List<int>>(
        downloadPath,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = res.data;
      if (bytes == null || bytes.isEmpty) {
        throw const UnknownAppException(
            'Document preview returned empty file.');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    throw const UnknownAppException('Unexpected server response format.');
  }
}
