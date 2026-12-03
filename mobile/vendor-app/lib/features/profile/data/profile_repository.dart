import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/storage/preferences_service.dart';
import '../../kyc/domain/kyc_validators.dart';
import 'models/vendor_profile_models.dart';
import 'profile_api_service.dart';

abstract class ProfileRepository {
  Future<VendorProfileDetails> fetchProfile();
  Future<VendorProfileDetails> updateProfile(
    VendorProfileUpdatePayload payload,
  );
  Future<VendorProfileDetails> uploadLogo({
    required Uint8List bytes,
    required String fileName,
    ProgressCallback? onSendProgress,
  });
  Future<VendorProfileDetails> removeLogo();
  Future<VendorSettingsSnapshot> fetchSettings();
  Future<({String message, bool twoFactorEnabled})> updateSecuritySettings(
    VendorSecurityUpdatePayload payload,
  );
  Future<VendorDeliverySettings> fetchDeliverySettings();
  Future<VendorDeliverySettings> updateDeliverySettings({
    String? dispatchCutoff,
    int? preparationTimeMins,
  });
}

class RemoteProfileRepository implements ProfileRepository {
  const RemoteProfileRepository({
    required ProfileApiService apiService,
    required PreferencesService preferences,
    required AppConfig config,
  })  : _apiService = apiService,
        _preferences = preferences,
        _config = config;

  final ProfileApiService _apiService;
  final PreferencesService _preferences;
  final AppConfig _config;

  String get _fallbackTenantId {
    final stored = _preferences.getTenantId()?.trim();
    return (stored != null && stored.isNotEmpty)
        ? stored
        : _config.defaultTenantId;
  }

  @override
  Future<VendorProfileDetails> fetchProfile() {
    return _apiService.fetchProfile(fallbackTenantId: _fallbackTenantId);
  }

  @override
  Future<VendorProfileDetails> updateProfile(
    VendorProfileUpdatePayload payload,
  ) {
    return _apiService.updateProfile(
      payload,
      fallbackTenantId: _fallbackTenantId,
    );
  }

  @override
  Future<VendorProfileDetails> uploadLogo({
    required Uint8List bytes,
    required String fileName,
    ProgressCallback? onSendProgress,
  }) {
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
    return _apiService.uploadLogo(
      bytes: bytes,
      fileName: fileName,
      fallbackTenantId: _fallbackTenantId,
      onSendProgress: onSendProgress,
    );
  }

  @override
  Future<VendorProfileDetails> removeLogo() {
    return _apiService.removeLogo(fallbackTenantId: _fallbackTenantId);
  }

  @override
  Future<VendorSettingsSnapshot> fetchSettings() {
    return _apiService.fetchSettings();
  }

  @override
  Future<({String message, bool twoFactorEnabled})> updateSecuritySettings(
    VendorSecurityUpdatePayload payload,
  ) {
    return _apiService.updateSecuritySettings(payload);
  }

  @override
  Future<VendorDeliverySettings> fetchDeliverySettings() {
    return _apiService.fetchDeliverySettings();
  }

  @override
  Future<VendorDeliverySettings> updateDeliverySettings({
    String? dispatchCutoff,
    int? preparationTimeMins,
  }) {
    return _apiService.updateDeliverySettings(
      dispatchCutoff: dispatchCutoff,
      preparationTimeMins: preparationTimeMins,
    );
  }
}
