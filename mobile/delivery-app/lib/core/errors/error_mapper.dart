import 'dart:io';
import 'package:dio/dio.dart';
import '../api/api_error.dart';
import 'app_exception.dart';

/// Maps low-level Dio, platform, and NestJS error payloads to safe [AppException] types.
class ErrorMapper {
  ErrorMapper._();

  static AppException fromDioException(DioException err) {
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const TimeoutException();
      case DioExceptionType.cancel:
        return const RequestCancelledException();
      case DioExceptionType.connectionError:
        return const NetworkException();
      case DioExceptionType.badCertificate:
        return const NetworkException(
            'Secure TLS connection validation failed.');
      case DioExceptionType.badResponse:
        return fromResponse(err.response);
      case DioExceptionType.unknown:
        if (err.error is SocketException ||
            err.error is HttpException ||
            (err.message?.toLowerCase().contains('socketexception') ?? false)) {
          return const NetworkException();
        }
        return const UnknownAppException();
    }
  }

  static AppException fromResponse(Response<dynamic>? response) {
    final status = response?.statusCode ?? 0;
    final parsed = ApiError.fromDynamic(response?.data, statusCode: status);
    final msg = parsed.message;

    return switch (status) {
      400 || 422 => ValidationException(
          msg,
          statusCode: status,
          fieldErrors: parsed.fieldErrors,
        ),
      401 => UnauthorizedException(msg),
      403 => ForbiddenException(msg),
      404 => NotFoundException(msg),
      409 => ConflictException(msg),
      410 => GoneException(msg),
      429 => RateLimitException(msg),
      >= 500 => ServerException(msg, status),
      _ => UnknownAppException(msg),
    };
  }

  /// Ensures UI never displays raw stack traces, tokens, or internal technical strings.
  static String toSafeUserMessage(Object error) {
    if (error is AppException) return error.message;
    if (error is DioException) return fromDioException(error).message;
    return const UnknownAppException().message;
  }
}
