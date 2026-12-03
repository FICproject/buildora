import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import 'models/vendor_profile_models.dart';

class ProfileApiService {
  const ProfileApiService(this._apiClient);

  final ApiClient _apiClient;

  Future<VendorProfileDetails> fetchProfile({
    String fallbackTenantId = 'tenant-buildora-blr',
  }) {
    return _apiClient.get<VendorProfileDetails>(
      ApiEndpoints.vendorProfile,
      parser: (dynamic data) => VendorProfileDetails.fromJson(
        Map<String, dynamic>.from(data as Map),
        fallbackTenantId: fallbackTenantId,
      ),
    );
  }

  Future<VendorProfileDetails> updateProfile(
    VendorProfileUpdatePayload payload, {
    String fallbackTenantId = 'tenant-buildora-blr',
  }) {
    return _apiClient.put<VendorProfileDetails>(
      ApiEndpoints.vendorProfile,
      data: payload.toJson(),
      parser: (dynamic data) => VendorProfileDetails.fromJson(
        Map<String, dynamic>.from(data as Map),
        fallbackTenantId: fallbackTenantId,
      ),
    );
  }

  Future<VendorProfileDetails> removeLogo({
    String fallbackTenantId = 'tenant-buildora-blr',
  }) {
    return _apiClient.put<VendorProfileDetails>(
      ApiEndpoints.vendorProfile,
      data: const <String, dynamic>{
        'logoUrl': '',
        'logoMetadata': null,
      },
      parser: (dynamic data) => VendorProfileDetails.fromJson(
        Map<String, dynamic>.from(data as Map),
        fallbackTenantId: fallbackTenantId,
      ),
    );
  }

  Future<VendorProfileDetails> uploadLogo({
    required Uint8List bytes,
    required String fileName,
    String fallbackTenantId = 'tenant-buildora-blr',
    ProgressCallback? onSendProgress,
  }) {
    final formData = FormData.fromMap(<String, dynamic>{
      'logo': MultipartFile.fromBytes(bytes, filename: fileName),
    });
    return _apiClient.uploadMultipart<VendorProfileDetails>(
      ApiEndpoints.profileUploadLogo,
      formData: formData,
      onSendProgress: onSendProgress,
      parser: (dynamic data) => VendorProfileDetails.fromJson(
        Map<String, dynamic>.from(data as Map),
        fallbackTenantId: fallbackTenantId,
      ),
    );
  }

  Future<VendorSettingsSnapshot> fetchSettings() {
    return _apiClient.get<VendorSettingsSnapshot>(
      ApiEndpoints.vendorSettings,
      parser: (dynamic data) => VendorSettingsSnapshot.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  Future<({String message, bool twoFactorEnabled})> updateSecuritySettings(
    VendorSecurityUpdatePayload payload,
  ) {
    return _apiClient.put<({String message, bool twoFactorEnabled})>(
      ApiEndpoints.vendorSettingsSecurity,
      data: payload.toJson(),
      parser: (dynamic data) {
        final map = Map<String, dynamic>.from(data as Map);
        return (
          message: map['message']?.toString() ?? 'Security settings updated.',
          twoFactorEnabled: map['twoFactorEnabled'] == true,
        );
      },
    );
  }

  Future<VendorDeliverySettings> fetchDeliverySettings() {
    return _apiClient.get<VendorDeliverySettings>(
      ApiEndpoints.vendorDeliverySettings,
      parser: (dynamic data) => VendorDeliverySettings.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  Future<VendorDeliverySettings> updateDeliverySettings({
    String? dispatchCutoff,
    int? preparationTimeMins,
  }) {
    return _apiClient.put<VendorDeliverySettings>(
      ApiEndpoints.vendorDeliverySettings,
      data: <String, dynamic>{
        if (dispatchCutoff != null && dispatchCutoff.trim().isNotEmpty)
          'dispatchCutoff': dispatchCutoff.trim(),
        if (preparationTimeMins != null)
          'preparationTimeMins': preparationTimeMins,
      },
      parser: (dynamic data) {
        final map = Map<String, dynamic>.from(data as Map);
        final inner = map['data'] is Map
            ? Map<String, dynamic>.from(map['data'] as Map)
            : map;
        return VendorDeliverySettings.fromJson(inner);
      },
    );
  }
}
