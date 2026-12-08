import 'package:dio/dio.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../domain/entities/customer_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/auth_models.dart';

/// Production implementation backed by [AuthRemoteDataSource] and [AuthFoundationNotifier].
class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remote;
  final AuthFoundationNotifier _authFoundation;

  const AuthRepositoryImpl({
    required AuthRemoteDataSource remote,
    required AuthFoundationNotifier authFoundation,
  })  : _remote = remote,
        _authFoundation = authFoundation;

  @override
  Future<OtpRequestResult> requestOtp({
    required String phone,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _remote.requestOtp(phone: phone, cancelToken: cancelToken);
    } on ApiException catch (e) {
      throw _mapException(e, isVerify: false);
    } catch (e) {
      AppLogger.error('Auth', 'Unexpected OTP request failure');
      throw const AuthFailure(
        'Unable to send OTP right now. Please try again.',
        isRetryable: true,
      );
    }
  }

  @override
  Future<AuthSessionResult> verifyOtp({
    required String phone,
    required String otp,
    String? name,
    String? email,
    CancelToken? cancelToken,
  }) async {
    try {
      final result = await _remote.verifyOtp(
        phone: phone,
        otp: otp,
        name: name,
        email: email,
        cancelToken: cancelToken,
      );
      await _authFoundation.saveAuthenticatedSession(
        accessToken: result.accessToken,
        refreshToken: result.refreshToken,
        expiresInSeconds: result.expiresIn,
        user: result.user?.toMap(),
      );
      return result;
    } on ApiException catch (e) {
      throw _mapException(e, isVerify: true);
    } catch (e) {
      AppLogger.error('Auth', 'Unexpected OTP verification failure');
      throw const AuthFailure(
        'Unable to verify OTP right now. Please try again.',
        isRetryable: true,
      );
    }
  }

  @override
  Future<CustomerUser?> fetchCustomerProfile() async {
    try {
      return await _remote.getProfile();
    } on ApiException catch (e) {
      throw _mapException(e, isVerify: false);
    }
  }

  @override
  Future<void> logout() => _authFoundation.logout();

  AuthFailure _mapException(ApiException error, {required bool isVerify}) {
    if (error is NetworkException) {
      return const AuthFailure(
        'No internet connection detected. Please check your network and try again.',
        code: 'NETWORK_ERROR',
        isRetryable: true,
      );
    }
    if (error is TimeoutException) {
      return const AuthFailure(
        'Server took too long to respond. Please retry.',
        code: 'TIMEOUT',
        isRetryable: true,
      );
    }
    if (error is RequestCancelledException) {
      return const AuthFailure(
        'Request cancelled.',
        code: 'CANCELLED',
        isRetryable: false,
      );
    }
    if (error is RateLimitException) {
      return AuthFailure(
        error.message,
        code: error.code ?? 'RATE_LIMITED',
        retryAfterSeconds: error.retryAfterSeconds,
        isRetryable: true,
      );
    }
    if (error is ForbiddenException) {
      return AuthFailure(
        error.message,
        code: 'ACCOUNT_SUSPENDED',
        isAccountBlocked: true,
        isRetryable: false,
      );
    }
    if (error is UnauthorizedException) {
      return AuthFailure(
        error.message,
        code: isVerify ? 'OTP_INVALID_OR_EXPIRED' : 'UNAUTHORIZED',
        isRetryable: true,
      );
    }
    if (error is ValidationException) {
      return AuthFailure(
        error.message,
        code: error.code ?? 'VALIDATION_ERROR',
        isRetryable: false,
      );
    }
    if (error is ServerException) {
      return const AuthFailure(
        'BUILDORA 60 authentication service is temporarily unavailable. Please try again shortly.',
        code: 'SERVER_UNAVAILABLE',
        isRetryable: true,
      );
    }
    return AuthFailure(error.message, isRetryable: true);
  }
}
