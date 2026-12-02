/// Dart port of `packages/validation/src/index.ts` shared across vendor-web and NestJS backend.
class ValidationResult {
  const ValidationResult({
    required this.isValid,
    this.error,
    this.normalized,
  });

  final bool isValid;
  final String? error;
  final String? normalized;

  const ValidationResult.valid([String? normalizedValue])
      : isValid = true,
        error = null,
        normalized = normalizedValue;

  const ValidationResult.invalid(String errorMessage)
      : isValid = false,
        error = errorMessage,
        normalized = null;
}

class PasswordCriteria {
  const PasswordCriteria({
    required this.hasLength,
    required this.hasUppercase,
    required this.hasLowercase,
    required this.hasDigit,
    required this.hasSpecial,
    required this.noSpaces,
  });

  final bool hasLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasDigit;
  final bool hasSpecial;
  final bool noSpaces;

  int get score {
    var count = 0;
    if (hasLength) count++;
    if (hasUppercase) count++;
    if (hasLowercase) count++;
    if (hasDigit) count++;
    if (hasSpecial) count++;
    return count;
  }

  bool get isStrong => score == 5 && noSpaces;
}

abstract final class VendorValidators {
  static final RegExp _nameRegex = RegExp(
    r"^[\p{L}][\p{L}\p{M} .'-]{1,99}$",
    unicode: true,
  );
  static final RegExp _letterRegex = RegExp(r'\p{L}', unicode: true);
  static final RegExp _emailRegex = RegExp(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$",
  );
  static final RegExp _indianMobileRegex = RegExp(r'^[6-9][0-9]{9}$');
  static final RegExp _pincodeRegex = RegExp(r'^[1-9][0-9]{5}$');
  static final RegExp _legalBusinessNameRegex = RegExp(
    r"^[\p{L}\p{N}][\p{L}\p{N}\p{M}\s.&,'\-/()]{1,149}$",
    unicode: true,
  );
  static final RegExp _storeNameRegex = RegExp(
    r"^[\p{L}\p{N}][\p{L}\p{N}\p{M}\s.&,'\-/()]{1,99}$",
    unicode: true,
  );
  static final RegExp _cityOrStateRegex = RegExp(
    r'^[\p{L}][\p{L}\p{M}\s.\-/()]{1,79}$',
    unicode: true,
  );
  static final RegExp _addressRegex = RegExp(
    r"^[\p{L}\p{N}\p{M}\s.,\-/#()&:'\r\n]{5,250}$",
    unicode: true,
  );
  static final RegExp _websiteRegex = RegExp(
    r'^https?:\/\/([a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}(:\d+)?(\/[^\s]*)?$',
    caseSensitive: false,
  );
  static final RegExp _passwordSpecialRegex = RegExp(
    r'''[!@#$%^&*()_+\-=\[\]{};':"\\|,.<>\/?`~]''',
  );

  static ValidationResult validateName(
    String raw, {
    String fieldLabel = 'Full Name',
  }) {
    final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) {
      return ValidationResult.invalid('$fieldLabel is required.');
    }
    if (trimmed.length < 2) {
      return ValidationResult.invalid(
        '$fieldLabel must be at least 2 characters long.',
      );
    }
    if (trimmed.length > 100) {
      return ValidationResult.invalid(
        '$fieldLabel cannot exceed 100 characters.',
      );
    }
    if (RegExp(r'\d').hasMatch(trimmed)) {
      return ValidationResult.invalid('$fieldLabel must not contain numbers.');
    }
    if (!_nameRegex.hasMatch(trimmed)) {
      return ValidationResult.invalid(
        '$fieldLabel must contain only letters, spaces, dots, hyphens, or apostrophes.',
      );
    }
    if (_letterRegex.allMatches(trimmed).length < 2) {
      return ValidationResult.invalid(
        '$fieldLabel must contain at least 2 alphabetic letters.',
      );
    }
    return ValidationResult.valid(trimmed);
  }

  static ValidationResult validateEmail(String raw) {
    final clean = raw.trim().toLowerCase();
    if (clean.isEmpty) {
      return const ValidationResult.invalid(
        'Please enter a valid business email address.',
      );
    }
    if (clean.length > 100) {
      return const ValidationResult.invalid(
        'Email address cannot exceed 100 characters.',
      );
    }
    if (RegExp(r'\s').hasMatch(clean) || clean.contains('..')) {
      return const ValidationResult.invalid(
        'Please enter a valid business email address.',
      );
    }
    if (!_emailRegex.hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Please enter a valid business email address.',
      );
    }
    final parts = clean.split('@');
    if (parts.length != 2 ||
        parts[0].isEmpty ||
        parts[1].isEmpty ||
        parts[0].startsWith('.') ||
        parts[0].endsWith('.')) {
      return const ValidationResult.invalid(
        'Please enter a valid business email address.',
      );
    }
    final tld = parts[1].split('.').last;
    if (tld.length < 2 ||
        !RegExp(r'^[a-z]{2,}$', caseSensitive: false).hasMatch(tld)) {
      return const ValidationResult.invalid(
        'Please enter a valid business email address.',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateIndianMobile(String raw) {
    if (raw.trim().isEmpty || !_indianMobileRegex.hasMatch(raw)) {
      return const ValidationResult.invalid(
        'Enter a valid 10-digit mobile number starting with 6–9.',
      );
    }
    return ValidationResult.valid(raw);
  }

  static ValidationResult validateIdentifier(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) {
      return const ValidationResult.invalid(
        'Please enter your registered email or 10-digit mobile number.',
      );
    }
    if (clean.contains('@')) {
      return validateEmail(clean);
    }
    final candidate = clean.startsWith('+91')
        ? clean.substring(3).replaceAll(RegExp(r'\s+'), '')
        : clean;
    final phoneResult = validateIndianMobile(candidate);
    if (!phoneResult.isValid) {
      return const ValidationResult.invalid(
        'Enter a valid business email or 10-digit mobile number starting with 6–9.',
      );
    }
    return ValidationResult.valid(candidate);
  }

  static PasswordCriteria inspectPassword(String raw) {
    return PasswordCriteria(
      hasLength: raw.length >= 8 && raw.length <= 128,
      hasUppercase: RegExp(r'[A-Z]').hasMatch(raw),
      hasLowercase: RegExp(r'[a-z]').hasMatch(raw),
      hasDigit: RegExp(r'[0-9]').hasMatch(raw),
      hasSpecial: _passwordSpecialRegex.hasMatch(raw),
      noSpaces: !RegExp(r'\s').hasMatch(raw),
    );
  }

  static ValidationResult validatePassword(String raw) {
    if (raw.isEmpty) {
      return const ValidationResult.invalid('Password is required.');
    }
    if (raw.length > 128) {
      return const ValidationResult.invalid(
        'Password cannot exceed 128 characters.',
      );
    }
    final criteria = inspectPassword(raw);
    if (!criteria.noSpaces) {
      return const ValidationResult.invalid(
        'Password must not contain spaces.',
      );
    }
    if (!criteria.isStrong) {
      return const ValidationResult.invalid(
        'Password does not meet the required security criteria.',
      );
    }
    return ValidationResult.valid(raw);
  }

  static ValidationResult validateConfirmPassword(
    String password,
    String confirmPassword,
  ) {
    if (confirmPassword.isEmpty) {
      return const ValidationResult.invalid('Please confirm your password.');
    }
    if (password != confirmPassword) {
      return const ValidationResult.invalid('Passwords do not match.');
    }
    return ValidationResult.valid(confirmPassword);
  }

  static ValidationResult validateOtp(String raw) {
    final clean = raw.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Please enter the 6-digit verification code.',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateLegalBusinessName(String raw) {
    final clean = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) {
      return const ValidationResult.invalid(
        'Legal Entity Business Name is required.',
      );
    }
    if (clean.length < 2) {
      return const ValidationResult.invalid(
        'Legal Entity Business Name must be at least 2 characters long.',
      );
    }
    if (clean.length > 150) {
      return const ValidationResult.invalid(
        'Legal Entity Business Name cannot exceed 150 characters.',
      );
    }
    if (!_legalBusinessNameRegex.hasMatch(clean) ||
        _letterRegex.allMatches(clean).length < 2) {
      return const ValidationResult.invalid(
        'Enter a valid Legal Entity Business Name.',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateStoreName(String raw) {
    final clean = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) {
      return const ValidationResult.invalid(
        'Trade Name / Store Name is required.',
      );
    }
    if (clean.length < 2) {
      return const ValidationResult.invalid(
        'Trade Name / Store Name must be at least 2 characters long.',
      );
    }
    if (clean.length > 100) {
      return const ValidationResult.invalid(
        'Trade Name / Store Name cannot exceed 100 characters.',
      );
    }
    if (!_storeNameRegex.hasMatch(clean) ||
        _letterRegex.allMatches(clean).length < 2) {
      return const ValidationResult.invalid(
        'Enter a valid Trade Name / Store Name.',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateYearOfEstablishment(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) {
      return const ValidationResult.valid('');
    }
    if (!RegExp(r'^\d{4}$').hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Year must be a 4-digit number (e.g. 2018).',
      );
    }
    final year = int.parse(clean);
    final currentYear = DateTime.now().year;
    if (year < 1800 || year > currentYear) {
      return ValidationResult.invalid(
        'Year must be between 1800 and $currentYear.',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateWebsite(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) {
      return const ValidationResult.valid('');
    }
    if (clean.length > 200 || !_websiteRegex.hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Enter a valid website URL starting with http:// or https://.',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateBusinessDescription(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) {
      return const ValidationResult.valid('');
    }
    if (clean.length > 1000) {
      return const ValidationResult.invalid(
        'Description cannot exceed 1000 characters.',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validatePincode(String raw) {
    if (raw.trim().isEmpty || !_pincodeRegex.hasMatch(raw)) {
      return const ValidationResult.invalid(
        'Enter a valid 6-digit pincode starting with 1–9.',
      );
    }
    return ValidationResult.valid(raw);
  }

  static ValidationResult validateCityOrState(
    String raw, {
    String fieldLabel = 'Location',
  }) {
    final clean = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) {
      return ValidationResult.invalid('$fieldLabel is required.');
    }
    if (clean.length < 2 || clean.length > 80) {
      return ValidationResult.invalid(
        '$fieldLabel must be between 2 and 80 characters.',
      );
    }
    if (!_cityOrStateRegex.hasMatch(clean)) {
      return ValidationResult.invalid(
        '$fieldLabel must contain alphabetic characters only.',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateAddress(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) {
      return const ValidationResult.invalid(
        'Registered business address is required.',
      );
    }
    if (clean.length < 5) {
      return const ValidationResult.invalid(
        'Address must be at least 5 characters long.',
      );
    }
    if (clean.length > 250) {
      return const ValidationResult.invalid(
        'Address cannot exceed 250 characters.',
      );
    }
    if (!_addressRegex.hasMatch(clean) ||
        !RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Enter a valid street and building address.',
      );
    }
    return ValidationResult.valid(clean);
  }

  /// Masks a mobile number or email for OTP confirmation displays (`XXXXXX2345` / `v***@domain.com`).
  static String maskIdentifier(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return '';
    if (clean.contains('@')) {
      final parts = clean.split('@');
      final local = parts[0];
      final domain = parts.length > 1 ? parts[1] : '';
      if (local.length <= 2) {
        return '${local.isEmpty ? '*' : local[0]}***@$domain';
      }
      return '${local.substring(0, 2)}***@$domain';
    }
    final digits = clean.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 4) {
      final last4 = digits.substring(digits.length - 4);
      return '+91 ${'•' * 6}$last4';
    }
    return clean;
  }
}
