/// Standardized NestJS error payload parser matching `{ statusCode, message, error, errors }`.
class ApiError {
  final int statusCode;
  final String message;
  final String? error;
  final Map<String, String>? fieldErrors;

  const ApiError({
    required this.statusCode,
    required this.message,
    this.error,
    this.fieldErrors,
  });

  factory ApiError.fromDynamic(dynamic data, {int statusCode = 0}) {
    if (data is Map<String, dynamic>) {
      final rawMessage = data['message'];
      String resolvedMessage;
      if (rawMessage is List && rawMessage.isNotEmpty) {
        resolvedMessage = rawMessage.first.toString();
      } else if (rawMessage is String && rawMessage.trim().isNotEmpty) {
        resolvedMessage = rawMessage.trim();
      } else {
        resolvedMessage = _defaultMessageForStatus(statusCode);
      }

      Map<String, String>? fields;
      if (data['errors'] is Map) {
        fields = (data['errors'] as Map).map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        );
      }

      return ApiError(
        statusCode: (data['statusCode'] as num?)?.toInt() ?? statusCode,
        message: resolvedMessage,
        error: data['error']?.toString(),
        fieldErrors: fields,
      );
    }

    return ApiError(
      statusCode: statusCode,
      message: _defaultMessageForStatus(statusCode),
    );
  }

  static String _defaultMessageForStatus(int status) => switch (status) {
        400 || 422 => 'Invalid input. Please check the entered details.',
        401 => 'Your session has expired. Please sign in again.',
        403 => 'You are not authorized to perform this action.',
        404 => 'Requested resource was not found.',
        409 => 'This task or record has already been updated.',
        429 => 'Too many requests. Please try again shortly.',
        >= 500 =>
          'Server encountered an unexpected error. Please retry shortly.',
        _ => 'Request failed. Please try again.',
      };
}
