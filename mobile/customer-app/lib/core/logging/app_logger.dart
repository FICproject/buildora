import 'package:flutter/foundation.dart';

/// Development-only structured logger that redacts secrets, OTPs, and JWTs.
class AppLogger {
  static bool enabled = !kReleaseMode;

  static const Set<String> _sensitiveKeys = {
    'authorization',
    'password',
    'otp',
    'devotp',
    'devotphint',
    'token',
    'accesstoken',
    'refreshtoken',
    'razorpay_signature',
    'razorpaysignature',
    'keysecret',
    'secret',
    'phone',
  };

  static void debug(String tag, String message, [Object? data]) {
    if (!enabled) return;
    final suffix = data != null ? ' | ${_sanitize(data)}' : '';
    debugPrint('[B60][$tag] $message$suffix');
  }

  static void warn(String tag, String message, [Object? error]) {
    if (!enabled) return;
    final suffix = error != null ? ' | ${_sanitize(error)}' : '';
    debugPrint('[B60][WARN][$tag] $message$suffix');
  }

  static void error(String tag, String message, [Object? error]) {
    if (!enabled) return;
    final suffix = error != null ? ' | ${_sanitize(error)}' : '';
    debugPrint('[B60][ERROR][$tag] $message$suffix');
  }

  /// Recursively redacts sensitive fields before logging maps/lists.
  static Object? sanitizeForLog(Object? value) => _sanitize(value);

  static Object? _sanitize(Object? value) {
    if (value is Map) {
      return value.map((k, v) {
        final keyLower = k.toString().toLowerCase();
        if (_sensitiveKeys.contains(keyLower)) {
          return MapEntry(k.toString(), '***REDACTED***');
        }
        return MapEntry(k.toString(), _sanitize(v));
      });
    }
    if (value is List) {
      return value.map(_sanitize).toList();
    }
    return value;
  }
}
