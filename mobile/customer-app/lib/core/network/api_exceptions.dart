import 'package:dio/dio.dart';

/// Base exception for all BUILDORA API / network failures.
sealed class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;

  const ApiException(this.message, {this.statusCode, this.code});

  @override
  String toString() => message;
}

class NetworkException extends ApiException {
  const NetworkException([
    super.message = 'Unable to connect. Please check your internet connection.',
  ]) : super(statusCode: null);
}

enum TimeoutKind { connection, send, receive }

class TimeoutException extends ApiException {
  final TimeoutKind kind;

  const TimeoutException([
    super.message =
        'Connection timed out. Please check your internet connection and retry.',
    this.kind = TimeoutKind.connection,
  ]) : super(statusCode: 408);
}

class RequestCancelledException extends ApiException {
  const RequestCancelledException([
    super.message = 'Request was cancelled.',
  ]) : super(statusCode: null, code: 'CANCELLED');
}

class UnauthorizedException extends ApiException {
  const UnauthorizedException([
    super.message = 'Your session has expired. Please sign in again.',
  ]) : super(statusCode: 401);
}

class ForbiddenException extends ApiException {
  const ForbiddenException([
    super.message = 'You do not have permission to perform this action.',
  ]) : super(statusCode: 403);
}

class NotFoundException extends ApiException {
  const NotFoundException([
    super.message = 'Requested resource was not found.',
  ]) : super(statusCode: 404);
}

class ValidationException extends ApiException {
  final List<String> errors;

  const ValidationException(
    super.message, {
    super.statusCode = 400,
    super.code,
    this.errors = const [],
  });
}

class RateLimitException extends ApiException {
  final int retryAfterSeconds;

  const RateLimitException(
    super.message, {
    this.retryAfterSeconds = 30,
    super.code,
  }) : super(statusCode: 429);
}

class ServerException extends ApiException {
  const ServerException([
    super.message = 'Something went wrong on the server. Please try again.',
    int? statusCode,
  ]) : super(statusCode: statusCode);
}

class UnknownApiException extends ApiException {
  const UnknownApiException([
    super.message = 'An unexpected error occurred. Please try again.',
    int? statusCode,
  ]) : super(statusCode: statusCode);
}

ApiException mapDioException(DioException error) {
  switch (error.type) {
    case DioExceptionType.cancel:
      return const RequestCancelledException();
    case DioExceptionType.connectionTimeout:
      return const TimeoutException(
        'Connection timed out while reaching the server. Please check your internet connection and retry.',
        TimeoutKind.connection,
      );
    case DioExceptionType.sendTimeout:
      return const TimeoutException(
        'Upload timed out. Please check your connection and retry.',
        TimeoutKind.send,
      );
    case DioExceptionType.receiveTimeout:
      return const TimeoutException(
        'Server is taking longer than expected. Please try again.',
        TimeoutKind.receive,
      );
    case DioExceptionType.connectionError:
      return const NetworkException();
    case DioExceptionType.badCertificate:
      return const NetworkException(
        'Unable to verify a secure connection to the server.',
      );
    case DioExceptionType.badResponse:
    case DioExceptionType.unknown:
    default:
      break;
  }

  final response = error.response;
  if (response == null) {
    return const NetworkException();
  }

  final statusCode = response.statusCode;
  final data = response.data;

  String message = 'Request failed. Please try again.';
  String? code;
  int retryAfter = 30;
  List<String> validationErrors = const [];

  if (data is Map<String, dynamic>) {
    final rawMessage = data['message'];
    if (rawMessage is String && rawMessage.isNotEmpty) {
      message = rawMessage;
    } else if (rawMessage is List && rawMessage.isNotEmpty) {
      validationErrors = rawMessage.map((e) => e.toString()).toList();
      message = validationErrors.first;
    }
    if (data['code'] is String) {
      code = data['code'] as String;
    }
    if (data['retryAfterSeconds'] is num) {
      retryAfter = (data['retryAfterSeconds'] as num).toInt();
    }
    if (data['errors'] is List) {
      validationErrors =
          (data['errors'] as List).map((e) => e.toString()).toList();
    }
  }

  return switch (statusCode) {
    401 => UnauthorizedException(message),
    403 => ForbiddenException(message),
    404 => NotFoundException(message),
    429 => RateLimitException(
        message,
        retryAfterSeconds: retryAfter,
        code: code,
      ),
    400 || 409 || 422 => ValidationException(
        message,
        statusCode: statusCode,
        code: code,
        errors: validationErrors,
      ),
    _ when statusCode != null && statusCode >= 500 =>
      ServerException(message, statusCode),
    _ => UnknownApiException(message, statusCode),
  };
}
