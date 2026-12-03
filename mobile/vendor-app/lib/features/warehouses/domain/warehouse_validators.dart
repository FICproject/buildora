/// Pure Dart validation rules matching NestJS `VendorController` warehouse endpoints.
abstract final class WarehouseValidators {
  static final RegExp _pincodeRegex = RegExp(r'^[1-9][0-9]{5}$');
  static final RegExp _phoneRegex = RegExp(r'^[6-9][0-9]{9}$');
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _time24Regex = RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$');

  static String? validateName(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Warehouse name is required.';
    if (trimmed.length < 2) {
      return 'Warehouse name must be at least 2 characters.';
    }
    if (trimmed.length > 100) {
      return 'Warehouse name must be 100 characters or fewer.';
    }
    return null;
  }

  static String? validateAddressLine(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Street / plot address is required.';
    if (trimmed.length < 5) {
      return 'Enter complete plot number, street, or industrial area (min 5 chars).';
    }
    return null;
  }

  static String? validatePincode(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'PIN code is required.';
    if (!_pincodeRegex.hasMatch(trimmed)) {
      return 'Enter a valid 6-digit Indian PIN code.';
    }
    return null;
  }

  static String? validateCity(String? value) {
    if ((value ?? '').trim().isEmpty) return 'City is required.';
    return null;
  }

  static String? validateState(String? value) {
    if ((value ?? '').trim().isEmpty) return 'State is required.';
    return null;
  }

  static String? validateContactPerson(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Contact person name is required.';
    if (trimmed.length < 2) {
      return 'Contact person name must be at least 2 characters.';
    }
    return null;
  }

  static String? validatePhone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[\s\-+()]'), '').trim();
    final cleaned = digits.startsWith('91') && digits.length == 12
        ? digits.substring(2)
        : digits;
    if (cleaned.isEmpty) return 'Contact mobile number is required.';
    if (!_phoneRegex.hasMatch(cleaned)) {
      return 'Enter a valid 10-digit Indian mobile number.';
    }
    return null;
  }

  static String? validateOptionalEmail(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? validateOptionalLatitude(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed < -90 || parsed > 90) {
      return 'Latitude must be between -90 and 90.';
    }
    return null;
  }

  static String? validateOptionalLongitude(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed < -180 || parsed > 180) {
      return 'Longitude must be between -180 and 180.';
    }
    return null;
  }

  static String? validateOperatingHours(String opening, String closing) {
    final o = opening.trim();
    final c = closing.trim();
    if (!_time24Regex.hasMatch(o) || !_time24Regex.hasMatch(c)) {
      return 'Enter operating hours in 24-hour HH:mm format (e.g., 08:00 to 20:00).';
    }
    if (o.compareTo(c) >= 0) {
      return 'Closing time must be later than opening time.';
    }
    return null;
  }
}
