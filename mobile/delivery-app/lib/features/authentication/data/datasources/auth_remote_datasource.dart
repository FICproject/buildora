import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/auth_models.dart';

class AuthRemoteDataSource {
  final ApiClient _apiClient;

  const AuthRemoteDataSource(this._apiClient);

  Options get _publicOptions => Options(extra: const {'skipAuth': true});

  Future<OtpRequestResult> requestOtp({
    required String phone,
    required String purpose,
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.authRequestOtp,
        data: {
          'phone': phone,
          'purpose': purpose,
        },
        options: _publicOptions,
      );
      return AuthPayloadParser.parseOtpRequest(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<OtpVerifyResult> verifyOtp({
    required String phone,
    required String otp,
    required String purpose,
    String? challengeToken,
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.authVerifyOtp,
        data: {
          'phone': phone,
          'otp': otp,
          'purpose': purpose,
          if (challengeToken != null && challengeToken.isNotEmpty)
            'challengeToken': challengeToken,
        },
        options: _publicOptions,
      );
      return AuthPayloadParser.parseOtpVerify(
        _asMap(res.data),
        fallbackPurpose: purpose,
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<OtpVerifyResult> registerPartner(
    RegisterPartnerPayload payload,
  ) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.authRegister,
        data: payload.toJson(),
        options: _publicOptions,
      );
      return AuthPayloadParser.parseOtpVerify(
        _asMap(res.data),
        fallbackPurpose: 'REGISTER',
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<String?> refreshAccessToken(String refreshToken) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.authRefresh,
        data: {'refreshToken': refreshToken},
        options: _publicOptions,
      );
      final map = _asMap(res.data);
      final role = map['role']?.toString();
      final token = map['token']?.toString();
      if (role != 'DELIVERY_PARTNER' || token == null || token.isEmpty) {
        return null;
      }
      return token;
    } on DioException catch (e) {
      final mapped = ErrorMapper.fromDioException(e);
      if (mapped is UnauthorizedException || mapped is ForbiddenException) {
        return null;
      }
      rethrow;
    }
  }

  Future<AuthSessionResult> fetchSession() async {
    try {
      final res = await _apiClient.dio.get<dynamic>(ApiEndpoints.authSession);
      return AuthPayloadParser.parseSession(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<void> logout({String? refreshToken}) async {
    try {
      await _apiClient.dio.post<dynamic>(
        ApiEndpoints.authLogout,
        data: {
          if (refreshToken != null && refreshToken.isNotEmpty)
            'refreshToken': refreshToken,
        },
        options: _publicOptions,
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    throw const UnknownAppException('Unexpected server response format.');
  }
}
