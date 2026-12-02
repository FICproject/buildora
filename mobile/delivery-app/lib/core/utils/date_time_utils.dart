import 'package:intl/intl.dart';

/// Formatting utilities for ISO timestamps and currency/metrics without client guesses.
class DateTimeUtils {
  DateTimeUtils._();

  static final DateFormat _dateTimeFmt = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _dateOnlyFmt = DateFormat('dd MMM yyyy');
  static final DateFormat _timeOnlyFmt = DateFormat('hh:mm a');

  static DateTime? tryParseIso(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    return DateTime.tryParse(iso.trim())?.toLocal();
  }

  static String formatDateTime(String? iso, {String fallback = '—'}) {
    final dt = tryParseIso(iso);
    if (dt == null) return fallback;
    return _dateTimeFmt.format(dt);
  }

  static String formatDate(String? iso, {String fallback = '—'}) {
    final dt = tryParseIso(iso);
    if (dt == null) return fallback;
    return _dateOnlyFmt.format(dt);
  }

  static String formatTime(String? iso, {String fallback = '—'}) {
    final dt = tryParseIso(iso);
    if (dt == null) return fallback;
    return _timeOnlyFmt.format(dt);
  }
}
