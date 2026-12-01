import 'package:dio/dio.dart';
import '../../data/models/auth_models.dart';
import '../entities/customer_user.dart';

/// Result or typed failure returned cleanly from [AuthRepository] operations.
class AuthFailure implements Exception {
  final String message;
  final String? code;
  final int? retryAfterSeconds;
  final bool isRetryable;
  final bool isAccountBlocked;

  const AuthFailure(
    this.message, {
    this.code,
    this.retryAfterSeconds,
    this.isRetryable = false,
    this.isAccountBlocked = false,
  });

  @override
  String toString() => message;
}

/// Abstract authentication repository isolating UI/state from Dio/storage internals.
abstract class AuthRepository {
  Future<OtpRequestResult> requestOtp({
    required String phone,
    CancelToken? cancelToken,
  });

  Future<AuthSessionResult> verifyOtp({
    required String phone,
    required String otp,
    String? name,
    String? email,
    CancelToken? cancelToken,
  });

  Future<CustomerUser?> fetchCustomerProfile();

  Future<void> logout();
}
