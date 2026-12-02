import 'package:dio/dio.dart';

import 'app_exception.dart';

/// Maps [DioException], HTTP error payloads, and arbitrary failures into [AppException].
///
/// Supports standard NestJS error shapes and BUILDORA-specific codes such as
/// `429 ACCOUNT_LOCKED` verified in `apps/vendor-web/src/services/apiClient.ts`.
abstract final class ErrorMapper {
  static AppException map(Object error) {
    if (error is AppException) {
      return error;
    }
    if (error is DioException) {
      return fromDioException(error);
    }
    return const AppException(
      kind: AppErrorKind.unknown,
      message: 'Something went wrong. Please try again.',
    );
  }

  static AppException fromDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const AppException(
          kind: AppErrorKind.timeout,
          message:
              'Request timed out. The server may be waking up—please try again.',
        );
      case DioExceptionType.connectionError:
        return const AppException(
          kind: AppErrorKind.network,
          message:
              'No internet connection or unable to reach BUILDORA servers.',
        );
      case DioExceptionType.cancel:
        return const AppException(
          kind: AppErrorKind.cancelled,
          message: 'Request was cancelled.',
        );
      case DioExceptionType.badCertificate:
        return const AppException(
          kind: AppErrorKind.network,
          message: 'Secure connection verification failed.',
        );
      case DioExceptionType.badResponse:
        return _fromBadResponse(error.response);
      case DioExceptionType.unknown:
        return const AppException(
          kind: AppErrorKind.network,
          message:
              'Unable to complete the request. Please check your connection.',
        );
    }
  }

  static AppException _fromBadResponse(Response<dynamic>? response) {
    final status = response?.statusCode;
    final payload = response?.data;
    final parsed = _extractErrorPayload(payload);

    if (status == 401) {
      return AppException(
        kind: AppErrorKind.unauthorized,
        statusCode: status,
        errorCode: parsed.code,
        message:
            parsed.message ?? 'Your session has expired. Please sign in again.',
      );
    }

    if (status == 403) {
      return AppException(
        kind: AppErrorKind.forbidden,
        statusCode: status,
        errorCode: parsed.code,
        message: parsed.message ??
            'You do not have permission to perform this action.',
      );
    }

    if (status == 404) {
      return AppException(
        kind: AppErrorKind.notFound,
        statusCode: status,
        errorCode: parsed.code,
        message: parsed.message ?? 'The requested resource was not found.',
      );
    }

    if (status == 409) {
      return AppException(
        kind: AppErrorKind.conflict,
        statusCode: status,
        errorCode: parsed.code,
        message: parsed.message ?? 'A conflicting record already exists.',
      );
    }

    if (status == 400 || status == 422) {
      return AppException(
        kind: AppErrorKind.validation,
        statusCode: status,
        errorCode: parsed.code,
        message: parsed.message ?? 'Please check your inputs and try again.',
        details: parsed.fieldErrors != null
            ? <String, dynamic>{'fieldErrors': parsed.fieldErrors}
            : null,
      );
    }

    if (status == 429) {
      final retryAfterHeader = response?.headers.value('retry-after');
      final retrySeconds = parsed.retryAfterSeconds ??
          int.tryParse(retryAfterHeader ?? '') ??
          (parsed.minutesRemaining != null
              ? parsed.minutesRemaining! * 60
              : null);
      final isLocked = parsed.code == 'ACCOUNT_LOCKED';
      return AppException(
        kind: isLocked ? AppErrorKind.accountLocked : AppErrorKind.rateLimited,
        statusCode: status,
        errorCode: parsed.code,
        retryAfterSeconds: retrySeconds,
        message: parsed.message ??
            (isLocked
                ? 'Your account is temporarily locked due to multiple failed attempts.'
                : 'Too many requests. Please wait before trying again.'),
      );
    }

    if (status != null && status >= 500) {
      return AppException(
        kind: AppErrorKind.server,
        statusCode: status,
        errorCode: parsed.code,
        message: parsed.message ?? 'Server error. Please try again shortly.',
      );
    }

    return AppException(
      kind: AppErrorKind.unknown,
      statusCode: status,
      errorCode: parsed.code,
      message: parsed.message ?? 'Unexpected server response.',
    );
  }

  static _ParsedBackendError _extractErrorPayload(dynamic payload) {
    if (payload is! Map) {
      return const _ParsedBackendError();
    }
    final map = Map<String, dynamic>.from(payload);

    // Handle wrapped envelope: { success: false, error: { code, message, retryAfterSeconds } }
    // or standard NestJS shape: { statusCode, message, error, code, errors, minutesRemaining }
    final nestedError = map['error'];
    if (nestedError is Map) {
      final errMap = Map<String, dynamic>.from(nestedError);
      return _ParsedBackendError(
        code: errMap['code']?.toString() ?? map['code']?.toString(),
        message: _coerceMessage(errMap['message']),
        retryAfterSeconds: _toInt(errMap['retryAfterSeconds']),
        minutesRemaining: _toInt(errMap['minutesRemaining']),
        fieldErrors: errMap['errors'] is Map
            ? Map<String, dynamic>.from(errMap['errors'] as Map)
            : null,
      );
    }

    return _ParsedBackendError(
      code: map['code']?.toString(),
      message: _coerceMessage(map['message']),
      retryAfterSeconds: _toInt(map['retryAfterSeconds']),
      minutesRemaining: _toInt(map['minutesRemaining']),
      fieldErrors: map['errors'] is Map
          ? Map<String, dynamic>.from(map['errors'] as Map)
          : null,
    );
  }

  static String? _coerceMessage(dynamic raw) {
    if (raw is String && raw.trim().isNotEmpty) {
      return raw.trim();
    }
    if (raw is List && raw.isNotEmpty) {
      return raw.map((dynamic e) => e.toString()).join('\n');
    }
    return null;
  }

  static int? _toInt(dynamic raw) {
    if (raw is int) return raw;
    if (raw is String) return int.tryParse(raw);
    return null;
  }
}

class _ParsedBackendError {
  const _ParsedBackendError({
    this.code,
    this.message,
    this.retryAfterSeconds,
    this.minutesRemaining,
    this.fieldErrors,
  });

  final String? code;
  final String? message;
  final int? retryAfterSeconds;
  final int? minutesRemaining;
  final Map<String, dynamic>? fieldErrors;
}
