import 'package:dio/dio.dart';

import '../constants/api_endpoints.dart';
import '../constants/app_constants.dart';
import '../errors/app_exception.dart';
import '../network/api_client.dart';

/// Upload targets verified against `services/backend/api/src/modules/vendors/services/storage.service.ts`.
enum VendorUploadTarget {
  registrationLogo(
    endpoint: ApiEndpoints.registrationUploadLogo,
    fieldName: 'logo',
    allowPdf: false,
  ),
  profileLogo(
    endpoint: ApiEndpoints.profileUploadLogo,
    fieldName: 'logo',
    allowPdf: false,
  ),
  registrationKycDocument(
    endpoint: ApiEndpoints.registrationUploadDoc,
    fieldName: 'document',
    allowPdf: true,
  ),
  profileReplaceKycDocument(
    endpoint: ApiEndpoints.profileReplaceKycDoc,
    fieldName: 'document',
    allowPdf: true,
  ),
  productImage(
    endpoint: ApiEndpoints.productUploadImage,
    fieldName: 'image',
    allowPdf: false,
  );

  const VendorUploadTarget({
    required this.endpoint,
    required this.fieldName,
    required this.allowPdf,
  });

  final String endpoint;
  final String fieldName;
  final bool allowPdf;

  List<String> get allowedExtensions => allowPdf
      ? const <String>['jpg', 'jpeg', 'png', 'webp', 'pdf']
      : const <String>['jpg', 'jpeg', 'png', 'webp'];
}

/// Uploaded asset metadata returned by `StorageService` endpoints.
class UploadedAssetResult {
  const UploadedAssetResult({
    required this.url,
    this.publicId,
    this.width,
    this.height,
    this.bytes,
    this.format,
  });

  final String url;
  final String? publicId;
  final int? width;
  final int? height;
  final int? bytes;
  final String? format;

  factory UploadedAssetResult.fromJson(Map<String, dynamic> json) {
    return UploadedAssetResult(
      url: json['url']?.toString() ?? json['secure_url']?.toString() ?? '',
      publicId: json['publicId']?.toString(),
      width: (json['width'] as num?)?.toInt(),
      height: (json['height'] as num?)?.toInt(),
      bytes: (json['bytes'] as num?)?.toInt(),
      format: json['format']?.toString(),
    );
  }
}

/// Centralized file/image upload abstraction enforcing backend size and format constraints.
class VendorFileUploadService {
  VendorFileUploadService(this._apiClient);

  final ApiClient _apiClient;

  /// Validates extension and 5MB size cap before sending multipart bytes.
  void validateFileDescriptor({
    required VendorUploadTarget target,
    required String fileName,
    required int sizeBytes,
  }) {
    final extension = _extractExtension(fileName);
    if (!target.allowedExtensions.contains(extension)) {
      throw AppException(
        kind: AppErrorKind.validation,
        message:
            'Unsupported file format ".$extension". Allowed: ${target.allowedExtensions.join(', ').toUpperCase()}.',
      );
    }
    if (sizeBytes <= 0 || sizeBytes > AppConstants.maxUploadFileSizeBytes) {
      throw const AppException(
        kind: AppErrorKind.validation,
        message: 'File size must be greater than 0 and at most 5 MB.',
      );
    }
  }

  /// Uploads an in-memory byte payload to the backend endpoint matching [target].
  Future<UploadedAssetResult> uploadBytes({
    required VendorUploadTarget target,
    required List<int> bytes,
    required String fileName,
    Map<String, dynamic>? extraFields,
    ProgressCallback? onProgress,
  }) async {
    validateFileDescriptor(
      target: target,
      fileName: fileName,
      sizeBytes: bytes.length,
    );

    final formData = FormData.fromMap(<String, dynamic>{
      ...?extraFields,
      target.fieldName: MultipartFile.fromBytes(bytes, filename: fileName),
    });

    return _apiClient.uploadMultipart<UploadedAssetResult>(
      target.endpoint,
      formData: formData,
      onSendProgress: onProgress,
      parser: (data) => UploadedAssetResult.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  String _extractExtension(String fileName) {
    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex == fileName.length - 1) {
      return '';
    }
    return fileName.substring(dotIndex + 1).toLowerCase();
  }
}
