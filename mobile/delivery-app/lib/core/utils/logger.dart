import 'package:flutter/foundation.dart';

/// Development-safe logger that redacts secrets, tokens, OTPs, and PII.
class AppLogger {
  AppLogger._();

  static bool enabled = kDebugMode;

  static final RegExp _bearerPattern = RegExp(
    r'(Bearer\s+)[A-Za-z0-9\-_\.=]+',
    caseSensitive: false,
  );
  static final RegExp _sensitiveKeyPattern = RegExp(
    r'("?(?:token|accessToken|refreshToken|password|otp|aadhaar|aadhaarNumber|pan|panNumber|licenceNumber|docNumber|accountNumber|bankAccountNumber|ifsc|authorization)"?\s*:\s*")[^"]*(")',
    caseSensitive: false,
  );
  static final RegExp _panPattern = RegExp(
    r'\b[A-Z]{3}[CPHFATBLJG][A-Z][0-9]{4}[A-Z]\b',
  );
  static final RegExp _aadhaarPattern = RegExp(r'\b[2-9]\d{11}\b');

  static String sanitize(String input) {
    var output = input.replaceAllMapped(
      _bearerPattern,
      (m) => '${m.group(1)}[REDACTED]',
    );
    output = output.replaceAllMapped(
      _sensitiveKeyPattern,
      (m) => '${m.group(1)}[REDACTED]${m.group(2)}',
    );
    output = output.replaceAll(_panPattern, '[REDACTED_PAN]');
    output = output.replaceAll(_aadhaarPattern, '[REDACTED_AADHAAR]');
    return output;
  }

  static void debug(String tag, String message) {
    if (!enabled) return;
    debugPrint('[DEBUG][$tag] ${sanitize(message)}');
  }

  static void info(String tag, String message) {
    if (!enabled) return;
    debugPrint('[INFO][$tag] ${sanitize(message)}');
  }

  static void warn(String tag, String message, [Object? detail]) {
    if (!enabled) return;
    final suffix = detail != null ? ' | ${sanitize(detail.toString())}' : '';
    debugPrint('[WARN][$tag] ${sanitize(message)}$suffix');
  }

  static void error(String tag, String message, [Object? err, StackTrace? st]) {
    if (!enabled) return;
    final errText = err != null ? ' | ${sanitize(err.toString())}' : '';
    debugPrint('[ERROR][$tag] ${sanitize(message)}$errText');
    if (st != null && kDebugMode) {
      debugPrint(st.toString());
    }
  }
}
