import 'dart:developer' as developer;

/// Structured application logger that redacts credentials and sensitive PII.
///
/// Logs are emitted only when [enabled] is true (development debug builds).
class AppLogger {
  AppLogger({required this.enabled});

  final bool enabled;

  static const Set<String> _sensitiveKeys = <String>{
    'authorization',
    'token',
    'accesstoken',
    'access_token',
    'refreshtoken',
    'refresh_token',
    'password',
    'currentpassword',
    'newpassword',
    'otp',
    'pin',
    'aadhaar',
    'aadhaarnumber',
    'pan',
    'pannumber',
    'accountnumber',
    'ifsc',
  };

  void debug(String tag, String message, [Map<String, Object?>? context]) {
    if (!enabled) return;
    _emit('DEBUG', tag, message, context: context);
  }

  void info(String tag, String message, [Map<String, Object?>? context]) {
    if (!enabled) return;
    _emit('INFO', tag, message, context: context);
  }

  void warn(String tag, String message, [Map<String, Object?>? context]) {
    if (!enabled) return;
    _emit('WARN', tag, message, context: context);
  }

  void error(
    String tag,
    String message, {
    Object? err,
    StackTrace? stackTrace,
    Map<String, Object?>? context,
  }) {
    if (!enabled) return;
    _emit(
      'ERROR',
      tag,
      message,
      context: context,
      err: err,
      stackTrace: stackTrace,
    );
  }

  /// Returns a deep-redacted copy of [input] suitable for safe diagnostic logs.
  static Map<String, Object?> redactMap(Map<String, Object?> input) {
    final result = <String, Object?>{};
    for (final entry in input.entries) {
      final normalizedKey =
          entry.key.toLowerCase().replaceAll('-', '').replaceAll('_', '');
      if (_sensitiveKeys.contains(normalizedKey)) {
        result[entry.key] = '[REDACTED]';
      } else if (entry.value is Map) {
        final nested = Map<String, Object?>.from(entry.value! as Map);
        result[entry.key] = redactMap(nested);
      } else {
        result[entry.key] = entry.value;
      }
    }
    return result;
  }

  void _emit(
    String level,
    String tag,
    String message, {
    Map<String, Object?>? context,
    Object? err,
    StackTrace? stackTrace,
  }) {
    final safeContext =
        context == null || context.isEmpty ? '' : ' ${redactMap(context)}';
    developer.log(
      '[$level][$tag] $message$safeContext',
      name: 'BuildoraVendor',
      error: err,
      stackTrace: stackTrace,
    );
  }
}
