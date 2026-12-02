import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/preferences_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../domain/kyc_validators.dart';
import 'models/kyc_models.dart';

abstract class KycRepository {
  Future<KycRegistrationStatusSnapshot> fetchRegistrationStatus();
  Future<List<KycDocumentRecord>> fetchOwnKycDocuments();
  Future<KycDocumentRecord> fetchDocumentHistory(String docId);
  Future<Uint8List> downloadDocumentBytes(
    String docId, {
    bool download = false,
  });
  Future<VendorLogoUploadResult> uploadLogo({
    required Uint8List bytes,
    required String fileName,
    ProgressCallback? onProgress,
  });
  Future<KycDocumentRecord> uploadKycDocument({
    required Uint8List bytes,
    required String fileName,
    required KycDocumentType type,
    required String title,
    String? identificationNumber,
    ProgressCallback? onProgress,
  });
  Future<KycDocumentRecord> replaceOrFulfilDocument({
    required Uint8List bytes,
    required String fileName,
    required KycDocumentType type,
    required String title,
    String? docId,
    String? requestId,
    String? identificationNumber,
    ProgressCallback? onProgress,
  });
  Future<VendorSessionSummary> saveFullDraft(
    FullRegistrationSubmitPayload payload, {
    required int currentStep,
    String? vendorId,
  });
  Future<KycSubmitResponse> submitApplication(
    FullRegistrationSubmitPayload payload, {
    String? vendorId,
  });
  Future<VendorSessionSummary> resubmitApplication({String? notes});
}

class RemoteKycRepository implements KycRepository {
  RemoteKycRepository({
    required ApiClient apiClient,
    required SecureStorageService secureStorage,
    required PreferencesService preferences,
    required AppConfig config,
  })  : _apiClient = apiClient,
        _secureStorage = secureStorage,
        _preferences = preferences,
        _config = config;

  final ApiClient _apiClient;
  final SecureStorageService _secureStorage;
  final PreferencesService _preferences;
  final AppConfig _config;

  String get _fallbackTenantId {
    final stored = _preferences.getTenantId()?.trim();
    return (stored != null && stored.isNotEmpty)
        ? stored
        : _config.defaultTenantId;
  }

  @override
  Future<KycRegistrationStatusSnapshot> fetchRegistrationStatus() async {
    return _apiClient.get<KycRegistrationStatusSnapshot>(
      ApiEndpoints.registrationStatus,
      parser: (dynamic data) => KycRegistrationStatusSnapshot.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  @override
  Future<List<KycDocumentRecord>> fetchOwnKycDocuments() async {
    return _apiClient.get<List<KycDocumentRecord>>(
      ApiEndpoints.kycDocuments,
      parser: (dynamic data) {
        final map = Map<String, dynamic>.from(data as Map);
        final rawDocs = map['documents'];
        if (rawDocs is! List) return const <KycDocumentRecord>[];
        return rawDocs
            .whereType<Map>()
            .map(
              (m) => KycDocumentRecord.fromJson(Map<String, dynamic>.from(m)),
            )
            .toList();
      },
    );
  }

  @override
  Future<KycDocumentRecord> fetchDocumentHistory(String docId) async {
    return _apiClient.get<KycDocumentRecord>(
      ApiEndpoints.kycDocumentHistory(docId),
      parser: (dynamic data) {
        final map = Map<String, dynamic>.from(data as Map);
        final docMap = map['document'] is Map
            ? Map<String, dynamic>.from(map['document'] as Map)
            : map;
        return KycDocumentRecord.fromJson(docMap);
      },
    );
  }

  @override
  Future<Uint8List> downloadDocumentBytes(
    String docId, {
    bool download = false,
  }) async {
    return _apiClient.downloadBytes(
      ApiEndpoints.kycDocumentFile(docId),
      queryParameters: download ? <String, dynamic>{'download': 'true'} : null,
    );
  }

  @override
  Future<VendorLogoUploadResult> uploadLogo({
    required Uint8List bytes,
    required String fileName,
    ProgressCallback? onProgress,
  }) async {
    if (bytes.isEmpty || bytes.length > AppConstants.maxUploadFileSizeBytes) {
      throw const AppException(
        kind: AppErrorKind.validation,
        message: 'Business logo file size must be between 1 byte and 5 MB.',
      );
    }
    final detected = KycValidators.detectImageSignature(bytes);
    if (detected == null) {
      throw const AppException(
        kind: AppErrorKind.validation,
        message:
            'Invalid image file content. Upload a genuine JPG, JPEG, PNG, or WEBP logo.',
      );
    }

    final formData = FormData.fromMap(<String, dynamic>{
      'logo': MultipartFile.fromBytes(bytes, filename: fileName),
    });

    return _apiClient.uploadMultipart<VendorLogoUploadResult>(
      ApiEndpoints.registrationUploadLogo,
      formData: formData,
      onSendProgress: onProgress,
      parser: (dynamic data) => VendorLogoUploadResult.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  @override
  Future<KycDocumentRecord> uploadKycDocument({
    required Uint8List bytes,
    required String fileName,
    required KycDocumentType type,
    required String title,
    String? identificationNumber,
    ProgressCallback? onProgress,
  }) async {
    _validateKycDocBytes(bytes);

    final formData = FormData.fromMap(<String, dynamic>{
      'type': type.apiValue,
      'title': title,
      if (identificationNumber != null &&
          identificationNumber.trim().isNotEmpty)
        'identificationNumber': identificationNumber.trim(),
      'document': MultipartFile.fromBytes(bytes, filename: fileName),
    });

    return _apiClient.uploadMultipart<KycDocumentRecord>(
      ApiEndpoints.registrationUploadDoc,
      formData: formData,
      onSendProgress: onProgress,
      parser: (dynamic data) {
        final map = Map<String, dynamic>.from(data as Map);
        final docMap = map['document'] is Map
            ? Map<String, dynamic>.from(map['document'] as Map)
            : map;
        return KycDocumentRecord.fromJson(docMap);
      },
    );
  }

  @override
  Future<KycDocumentRecord> replaceOrFulfilDocument({
    required Uint8List bytes,
    required String fileName,
    required KycDocumentType type,
    required String title,
    String? docId,
    String? requestId,
    String? identificationNumber,
    ProgressCallback? onProgress,
  }) async {
    _validateKycDocBytes(bytes);

    final formData = FormData.fromMap(<String, dynamic>{
      'type': type.apiValue,
      'title': title,
      if (docId != null && docId.isNotEmpty) 'docId': docId,
      if (requestId != null && requestId.isNotEmpty) 'requestId': requestId,
      if (identificationNumber != null &&
          identificationNumber.trim().isNotEmpty)
        'identificationNumber': identificationNumber.trim(),
      'document': MultipartFile.fromBytes(bytes, filename: fileName),
    });

    return _apiClient.uploadMultipart<KycDocumentRecord>(
      ApiEndpoints.profileReplaceKycDoc,
      formData: formData,
      onSendProgress: onProgress,
      parser: (dynamic data) {
        final map = Map<String, dynamic>.from(data as Map);
        final docMap = map['document'] is Map
            ? Map<String, dynamic>.from(map['document'] as Map)
            : map;
        return KycDocumentRecord.fromJson(docMap);
      },
    );
  }

  @override
  Future<VendorSessionSummary> saveFullDraft(
    FullRegistrationSubmitPayload payload, {
    required int currentStep,
    String? vendorId,
  }) async {
    return _apiClient.put<VendorSessionSummary>(
      ApiEndpoints.registrationSaveDraft,
      data: <String, dynamic>{
        if (vendorId != null && vendorId.isNotEmpty) 'vendorId': vendorId,
        'currentStep': currentStep,
        'wizardData': payload.toWizardDataJson(),
      },
      parser: (dynamic data) {
        final map = Map<String, dynamic>.from(data as Map);
        return VendorSessionSummary.fromJson(
          map,
          fallbackTenantId: _fallbackTenantId,
          fallbackStatus: map['status']?.toString(),
          fallbackRedirectTo: map['redirectTo']?.toString(),
        );
      },
    );
  }

  @override
  Future<KycSubmitResponse> submitApplication(
    FullRegistrationSubmitPayload payload, {
    String? vendorId,
  }) async {
    final result = await _apiClient.post<KycSubmitResponse>(
      ApiEndpoints.registrationSubmit,
      data: <String, dynamic>{
        if (vendorId != null && vendorId.isNotEmpty) 'vendorId': vendorId,
        'wizardData': payload.toWizardDataJson(),
      },
      parser: (dynamic data) => KycSubmitResponse.fromJson(
        Map<String, dynamic>.from(data as Map),
        fallbackTenantId: _fallbackTenantId,
      ),
    );

    if (result.accessToken != null &&
        result.accessToken!.isNotEmpty &&
        VendorJwtInspector.isValidVendorTokenClaims(result.accessToken!)) {
      await _secureStorage.saveTokens(
        accessToken: result.accessToken!,
        refreshToken: result.refreshToken ?? '',
        vendorId: result.vendor.vendorId,
      );
    }

    return result;
  }

  @override
  Future<VendorSessionSummary> resubmitApplication({String? notes}) async {
    return _apiClient.post<VendorSessionSummary>(
      ApiEndpoints.registrationResubmit,
      data: <String, dynamic>{
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      parser: (dynamic data) {
        final map = Map<String, dynamic>.from(data as Map);
        return VendorSessionSummary.fromJson(
          map,
          fallbackTenantId: _fallbackTenantId,
          fallbackStatus: map['status']?.toString(),
          fallbackRedirectTo: map['redirectTo']?.toString(),
        );
      },
    );
  }

  void _validateKycDocBytes(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > AppConstants.maxUploadFileSizeBytes) {
      throw const AppException(
        kind: AppErrorKind.validation,
        message: 'KYC document file size must be between 1 byte and 5 MB.',
      );
    }
    final detected = KycValidators.detectKycDocumentSignature(bytes);
    if (detected == null) {
      throw const AppException(
        kind: AppErrorKind.validation,
        message:
            'Corrupted or unsupported document file. Upload a genuine PDF, JPG, JPEG, PNG, or WEBP file.',
      );
    }
  }
}
