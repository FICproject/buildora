import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Development-only structured logger that redacts secrets, OTPs, phones, and JWTs.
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

  static final RegExp _bearerPattern = RegExp(
    r'Bearer\s+[A-Za-z0-9\-_\.]+',
    caseSensitive: false,
  );
  static final RegExp _jwtPattern = RegExp(
    r'eyJ[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+',
  );
  static final RegExp _phonePattern = RegExp(r'(?<!\d)(\+91[\-\s]?)?[6-9]\d{9}(?!\d)');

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

  static void error(
    String tag,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    if (!enabled) return;
    final suffix = error != null ? ' | ${_sanitize(error)}' : '';
    debugPrint('[B60][ERROR][$tag] $message$suffix');
    if (stackTrace != null) {
      debugPrint('[B60][STACK][$tag] ${_sanitizeString(stackTrace.toString())}');
    }
  }

  /// Recursively redacts sensitive fields before logging maps/lists/strings.
  static Object? sanitizeForLog(Object? value) => _sanitize(value);

  static String _sanitizeString(String raw) {
    return raw
        .replaceAll(_bearerPattern, 'Bearer ***REDACTED***')
        .replaceAll(_jwtPattern, '***JWT_REDACTED***')
        .replaceAll(_phonePattern, '***PHONE_REDACTED***');
  }

  static Object? _sanitize(Object? value) {
    if (value is String) {
      return _sanitizeString(value);
    }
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
    if (value != null && value is! num && value is! bool) {
      return _sanitizeString(value.toString());
    }
    return value;
  }
}

/// Captures unexpected Riverpod provider errors in development logs without
/// exposing sensitive user credentials.
final class BuildoraProviderObserver extends ProviderObserver {
  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    final name =
        context.provider.name ?? context.provider.runtimeType.toString();
    AppLogger.error('Provider:$name', 'Provider threw exception', error, stackTrace);
  }
}
