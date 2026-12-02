import 'package:equatable/equatable.dart';

/// Base sealed exception hierarchy for BUILDORA 60 Delivery Partner App.
sealed class AppException extends Equatable implements Exception {
  final String message;
  final int? statusCode;
  final String? code;
  final Map<String, String>? fieldErrors;

  const AppException(
    this.message, {
    this.statusCode,
    this.code,
    this.fieldErrors,
  });

  @override
  List<Object?> get props => [message, statusCode, code, fieldErrors];

  @override
  String toString() => message;
}

class NetworkException extends AppException {
  const NetworkException([
    super.message =
        'Unable to connect to the server. Check your internet connection.',
  ]) : super(code: 'NETWORK_ERROR');
}

class TimeoutException extends AppException {
  const TimeoutException([
    super.message = 'Request timed out. Please try again.',
  ]) : super(code: 'TIMEOUT');
}

class RequestCancelledException extends AppException {
  const RequestCancelledException([super.message = 'Request was cancelled.'])
      : super(code: 'CANCELLED');
}

class UnauthorizedException extends AppException {
  const UnauthorizedException([
    super.message = 'Your session has expired. Please sign in again.',
  ]) : super(statusCode: 401, code: 'UNAUTHORIZED');
}

class ForbiddenException extends AppException {
  const ForbiddenException([
    super.message = 'You do not have permission to perform this action.',
  ]) : super(statusCode: 403, code: 'FORBIDDEN');
}

class NotFoundException extends AppException {
  const NotFoundException([
    super.message = 'Requested resource was not found.',
  ]) : super(statusCode: 404, code: 'NOT_FOUND');
}

class ConflictException extends AppException {
  const ConflictException([
    super.message = 'Action could not be completed due to a conflicting state.',
  ]) : super(statusCode: 409, code: 'CONFLICT');
}

class GoneException extends AppException {
  const GoneException([
    super.message = 'This request has expired and is no longer available.',
  ]) : super(statusCode: 410, code: 'GONE');
}

class ValidationException extends AppException {
  const ValidationException(
    super.message, {
    super.statusCode = 400,
    super.fieldErrors,
  }) : super(code: 'VALIDATION_ERROR');
}

class RateLimitException extends AppException {
  const RateLimitException([
    super.message = 'Too many requests. Please wait a moment and try again.',
  ]) : super(statusCode: 429, code: 'RATE_LIMITED');
}

class ServerException extends AppException {
  const ServerException([
    super.message =
        'Server encountered an unexpected error. Please retry shortly.',
    int? statusCode,
  ]) : super(statusCode: statusCode ?? 500, code: 'SERVER_ERROR');
}

class InvalidResponseException extends AppException {
  const InvalidResponseException([
    super.message = 'Received an unexpected response format from the server.',
  ]) : super(code: 'INVALID_RESPONSE');
}

class StorageException extends AppException {
  const StorageException([
    super.message = 'Failed to access secure device storage.',
  ]) : super(code: 'STORAGE_ERROR');
}

class SocketException extends AppException {
  const SocketException([
    super.message = 'Real-time dispatch connection interrupted.',
  ]) : super(code: 'SOCKET_ERROR');
}

class FirebaseInitException extends AppException {
  const FirebaseInitException([
    super.message = 'Push notification service initialization is unavailable.',
  ]) : super(code: 'FIREBASE_INIT_ERROR');
}

class UnknownAppException extends AppException {
  const UnknownAppException([
    super.message = 'Something went wrong. Please try again.',
  ]) : super(code: 'UNKNOWN');
}
