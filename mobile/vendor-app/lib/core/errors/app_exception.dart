import 'package:equatable/equatable.dart';

/// Categorized application error kinds mapped from Dio/backend/local failures.
enum AppErrorKind {
  network,
  timeout,
  unauthorized,
  forbidden,
  accountLocked,
  notFound,
  validation,
  conflict,
  rateLimited,
  server,
  cancelled,
  storage,
  unknown,
}

/// Typed, UI-safe exception propagated across repositories and Riverpod providers.
class AppException extends Equatable implements Exception {
  const AppException({
    required this.kind,
    required this.message,
    this.statusCode,
    this.errorCode,
    this.retryAfterSeconds,
    this.details,
  });

  final AppErrorKind kind;
  final String message;
  final int? statusCode;
  final String? errorCode;
  final int? retryAfterSeconds;
  final Map<String, dynamic>? details;

  bool get isRetryable =>
      kind == AppErrorKind.network ||
      kind == AppErrorKind.timeout ||
      kind == AppErrorKind.server;

  bool get requiresReauth => kind == AppErrorKind.unauthorized;

  @override
  List<Object?> get props => <Object?>[
        kind,
        message,
        statusCode,
        errorCode,
        retryAfterSeconds,
      ];

  @override
  String toString() =>
      'AppException(kind: $kind, statusCode: $statusCode, errorCode: $errorCode, message: $message)';
}
