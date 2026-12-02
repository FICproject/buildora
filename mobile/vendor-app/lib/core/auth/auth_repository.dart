import 'package:dio/dio.dart';

import '../../features/auth/data/models/auth_models.dart';
import '../config/app_config.dart';
import '../constants/api_endpoints.dart';
import '../errors/app_exception.dart';
import '../network/api_client.dart';
import '../storage/preferences_service.dart';
import '../storage/secure_storage_service.dart';
import 'auth_state.dart';

/// Contract for BUILDORA 60 Vendor Authentication, OTP verification,
/// Password Recovery, Session Management, and Phase 3 Registration Drafts.
abstract class AuthRepository {
  Future<bool> hasStoredSessionTokens();
  Future<VendorSessionSummary> fetchCurrentVendor();
  Future<AuthSessionResult> loginWithPassword({
    required String identifier,
    required String password,
    bool rememberMe = true,
  });
  Future<OtpRequestResponse> sendOtp({
    required String identifier,
    required VendorOtpType type,
  });
  Future<OtpVerifyResponse> verifyOtp({
    required String identifier,
    required VendorOtpType type,
    required String otp,
  });
  Future<AuthSessionResult> loginWithOtp({
    required String identifier,
    required String otp,
  });
  Future<OtpRequestResponse> forgotPasswordSendOtp({
    required String identifier,
  });
  Future<String> forgotPasswordReset({
    required String identifier,
    required String otp,
    required String newPassword,
    required String confirmPassword,
  });
  Future<AuthSessionResult> registerStep1(RegistrationStep1Request request);
  Future<VendorSessionSummary> saveRegistrationDraft(
    RegistrationDraftPayload payload, {
    String? vendorId,
  });
  Future<PincodeLookupResult> lookupPincode(String pincode);
  Future<void> logout();
  Future<void> clearLocalSession();
}

/// `ApiClient` + `SecureStorageService` implementation of [AuthRepository].
class RemoteAuthRepository implements AuthRepository {
  RemoteAuthRepository({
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
  Future<bool> hasStoredSessionTokens() async {
    final accessToken = await _secureStorage.readAccessToken();
    final refreshToken = await _secureStorage.readRefreshToken();
    return (accessToken != null && accessToken.isNotEmpty) ||
        (refreshToken != null && refreshToken.isNotEmpty);
  }

  static final Options _publicAuthOptions = Options(
    extra: <String, dynamic>{'skipAuth': true},
  );

  @override
  Future<VendorSessionSummary> fetchCurrentVendor() async {
    return _apiClient.get<VendorSessionSummary>(
      ApiEndpoints.authMe,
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
  Future<AuthSessionResult> loginWithPassword({
    required String identifier,
    required String password,
    bool rememberMe = true,
  }) async {
    final result = await _apiClient.post<AuthSessionResult>(
      ApiEndpoints.authLogin,
      options: _publicAuthOptions,
      data: <String, dynamic>{
        'identifier': identifier,
        'password': password,
        'rememberMe': rememberMe,
      },
      parser: (dynamic data) => AuthSessionResult.fromJson(
        Map<String, dynamic>.from(data as Map),
        fallbackTenantId: _fallbackTenantId,
      ),
    );
    await _validateAndPersistSession(result);
    return result;
  }

  @override
  Future<OtpRequestResponse> sendOtp({
    required String identifier,
    required VendorOtpType type,
  }) async {
    return _apiClient.post<OtpRequestResponse>(
      ApiEndpoints.authSendOtp,
      options: _publicAuthOptions,
      data: <String, dynamic>{
        'identifier': identifier,
        'type': type.apiValue,
      },
      parser: (dynamic data) =>
          OtpRequestResponse.fromJson(Map<String, dynamic>.from(data as Map)),
    );
  }

  @override
  Future<OtpVerifyResponse> verifyOtp({
    required String identifier,
    required VendorOtpType type,
    required String otp,
  }) async {
    return _apiClient.post<OtpVerifyResponse>(
      ApiEndpoints.authVerifyOtp,
      options: _publicAuthOptions,
      data: <String, dynamic>{
        'identifier': identifier,
        'type': type.apiValue,
        'otp': otp,
      },
      parser: (dynamic data) =>
          OtpVerifyResponse.fromJson(Map<String, dynamic>.from(data as Map)),
    );
  }

  @override
  Future<AuthSessionResult> loginWithOtp({
    required String identifier,
    required String otp,
  }) async {
    final result = await _apiClient.post<AuthSessionResult>(
      ApiEndpoints.authLoginOtp,
      options: _publicAuthOptions,
      data: <String, dynamic>{
        'identifier': identifier,
        'otp': otp,
      },
      parser: (dynamic data) => AuthSessionResult.fromJson(
        Map<String, dynamic>.from(data as Map),
        fallbackTenantId: _fallbackTenantId,
      ),
    );
    await _validateAndPersistSession(result);
    return result;
  }

  @override
  Future<OtpRequestResponse> forgotPasswordSendOtp({
    required String identifier,
  }) async {
    return _apiClient.post<OtpRequestResponse>(
      ApiEndpoints.authForgotPasswordSendOtp,
      options: _publicAuthOptions,
      data: <String, dynamic>{'identifier': identifier},
      parser: (dynamic data) =>
          OtpRequestResponse.fromJson(Map<String, dynamic>.from(data as Map)),
    );
  }

  @override
  Future<String> forgotPasswordReset({
    required String identifier,
    required String otp,
    required String newPassword,
    required String confirmPassword,
  }) async {
    return _apiClient.post<String>(
      ApiEndpoints.authForgotPasswordReset,
      options: _publicAuthOptions,
      data: <String, dynamic>{
        'identifier': identifier,
        'otp': otp,
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      },
      parser: (dynamic data) {
        if (data is Map) {
          return data['message']?.toString() ??
              'Password reset successfully. You can now sign in.';
        }
        return 'Password reset successfully. You can now sign in.';
      },
    );
  }

  @override
  Future<AuthSessionResult> registerStep1(
    RegistrationStep1Request request,
  ) async {
    final result = await _apiClient.post<AuthSessionResult>(
      ApiEndpoints.registrationStep1,
      options: _publicAuthOptions,
      data: request.toJson(),
      parser: (dynamic data) => AuthSessionResult.fromJson(
        Map<String, dynamic>.from(data as Map),
        fallbackTenantId: _fallbackTenantId,
      ),
    );
    await _validateAndPersistSession(result);
    return result;
  }

  @override
  Future<VendorSessionSummary> saveRegistrationDraft(
    RegistrationDraftPayload payload, {
    String? vendorId,
  }) async {
    return _apiClient.put<VendorSessionSummary>(
      ApiEndpoints.registrationSaveDraft,
      data: payload.toJson(vendorId: vendorId),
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
  Future<PincodeLookupResult> lookupPincode(String pincode) async {
    return _apiClient.get<PincodeLookupResult>(
      ApiEndpoints.pincodeLookup(pincode),
      options: _publicAuthOptions,
      parser: (dynamic data) =>
          PincodeLookupResult.fromJson(Map<String, dynamic>.from(data as Map)),
    );
  }

  @override
  Future<void> logout() async {
    try {
      await _apiClient.post<dynamic>(ApiEndpoints.authLogout);
    } finally {
      await clearLocalSession();
    }
  }

  @override
  Future<void> clearLocalSession() async {
    await _secureStorage.clearSession();
  }

  Future<void> _validateAndPersistSession(AuthSessionResult result) async {
    if (result.accessToken.isEmpty ||
        !VendorJwtInspector.isValidVendorTokenClaims(result.accessToken) ||
        result.vendor.vendorId.isEmpty) {
      throw const AppException(
        kind: AppErrorKind.forbidden,
        message: 'Unauthorized role or invalid vendor session token.',
      );
    }

    await _secureStorage.saveTokens(
      accessToken: result.accessToken,
      refreshToken: result.refreshToken ?? '',
      vendorId: result.vendor.vendorId,
    );
  }
}
