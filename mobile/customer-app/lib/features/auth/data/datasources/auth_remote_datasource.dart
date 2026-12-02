import 'package:dio/dio.dart';
import '../../../../config/app_config.dart';
import '../../../../config/environment.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../models/auth_models.dart';

/// Remote data source communicating with the NestJS `/api/v1/auth` and `/api/v1/customer/profile` APIs.
class AuthRemoteDataSource {
  final BuildoraApiClient _apiClient;
  final AppConfig _config;

  const AuthRemoteDataSource({
    required BuildoraApiClient apiClient,
    required AppConfig config,
  })  : _apiClient = apiClient,
        _config = config;

  bool get _allowDevOtpDisplay => _config.env != AppEnvironment.production;

  Future<OtpRequestResult> requestOtp({
    required String phone,
    CancelToken? cancelToken,
  }) async {
    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.requestOtp,
      data: <String, dynamic>{'phone': phone},
      cancelToken: cancelToken,
      unwrap: false,
    );
    if (raw is! Map<String, dynamic>) {
      throw const UnknownApiException(
          'Unexpected server response during OTP request.');
    }
    return OtpRequestResult.fromJson(
      raw,
      allowDevOtpDisplay: _allowDevOtpDisplay,
    );
  }

  Future<AuthSessionResult> verifyOtp({
    required String phone,
    required String otp,
    String? name,
    String? email,
    CancelToken? cancelToken,
  }) async {
    final body = <String, dynamic>{
      'phone': phone,
      'otp': otp,
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
    };

    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.verifyOtp,
      data: body,
      cancelToken: cancelToken,
      unwrap: false,
    );
    if (raw is! Map<String, dynamic>) {
      throw const UnknownApiException(
          'Unexpected server response during OTP verification.');
    }
    final result = AuthSessionResult.fromJson(raw);
    if (!result.success || result.accessToken.isEmpty) {
      throw ValidationException(result.message);
    }
    return result;
  }

  Future<String?> refreshAccessToken({required String refreshToken}) async {
    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.refreshToken,
      data: <String, dynamic>{'refreshToken': refreshToken},
      unwrap: false,
    );
    if (raw is Map<String, dynamic>) {
      final token =
          (raw['token'] ?? (raw['data'] as Map?)?['token'])?.toString();
      if (token != null && token.isNotEmpty) {
        return token;
      }
    }
    return null;
  }

  Future<({bool authenticated, bool suspended, CustomerUserModel? user})>
      getSession() async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.session,
      unwrap: false,
    );
    if (raw is! Map<String, dynamic>) {
      return (authenticated: false, suspended: false, user: null);
    }
    final authenticated = raw['authenticated'] as bool? ?? false;
    final suspended = raw['suspended'] as bool? ?? false;
    final userRaw = raw['user'];
    return (
      authenticated: authenticated,
      suspended: suspended,
      user: userRaw is Map<String, dynamic>
          ? CustomerUserModel.fromJson(userRaw)
          : null,
    );
  }

  Future<void> logout({String? refreshToken}) async {
    await _apiClient.post<dynamic>(
      ApiEndpoints.logout,
      data: refreshToken != null && refreshToken.isNotEmpty
          ? <String, dynamic>{'refreshToken': refreshToken}
          : const <String, dynamic>{},
      unwrap: false,
    );
  }

  Future<CustomerUserModel?> getProfile() async {
    final raw = await _apiClient.get<dynamic>(ApiEndpoints.customerProfile);
    if (raw is Map<String, dynamic>) {
      return CustomerUserModel.fromJson(raw);
    }
    return null;
  }

  Future<CustomerUserModel?> updateProfile(Map<String, dynamic> updates) async {
    final raw = await _apiClient.put<dynamic>(
      ApiEndpoints.customerProfile,
      data: updates,
    );
    if (raw is Map<String, dynamic>) {
      return CustomerUserModel.fromJson(raw);
    }
    return null;
  }
}
