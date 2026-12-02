import 'package:intl/intl.dart';

/// Shared business constants, formatters, and validators matching Customer Web & Backend rules.
class AppConstants {
  AppConstants._();

  static const String brandName = 'BUILDORA 60';
  static const String brandTagline =
      '60-Minute Construction Materials Delivery';
  static const String supportPhone = '18006028453';
  static const String defaultPincode = '560072';
  static const String defaultCity = 'Bengaluru';
  static const int maxSearchHistoryItems = 5;
  static const int defaultProductsPageSize = 24;

  static final RegExp indianMobileRegex = RegExp(r'^[6-9]\d{9}$');
  static final RegExp indianPincodeRegex = RegExp(r'^[1-9][0-9]{5}$');
  static final RegExp gstinRegex = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$',
  );
  static final RegExp emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  static final NumberFormat _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _inrDecimalFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  /// Formats an amount in INR (omits `.00` for whole numbers matching web `formatCurrency`).
  static String formatInr(num amount) {
    if (amount % 1 == 0) {
      return _inrFormat.format(amount);
    }
    return _inrDecimalFormat.format(amount);
  }

  /// Extracts last 10 digits if valid Indian mobile, else null.
  static String? normalizeIndianMobile(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final ten =
        digits.length > 10 ? digits.substring(digits.length - 10) : digits;
    return indianMobileRegex.hasMatch(ten) ? ten : null;
  }

  static bool isValidGstin(String value) =>
      gstinRegex.hasMatch(value.trim().toUpperCase());

  static bool isValidPincode(String value) =>
      indianPincodeRegex.hasMatch(value.trim());
}
