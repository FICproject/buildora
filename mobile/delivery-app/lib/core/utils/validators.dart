/// Reusable input validation & masking helpers for BUILDORA 60 Delivery Partner forms.
class Validators {
  Validators._();

  static final RegExp _indianMobileRegex = RegExp(r'^[6-9]\d{9}$');
  static final RegExp _otpRegex = RegExp(r'^\d{4,6}$');
  static final RegExp _pincodeRegex = RegExp(r'^[1-9]\d{5}$');
  static final RegExp _emailRegex =
      RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');
  static final RegExp _vehicleNumberRegex =
      RegExp(r'^[A-Z]{2}[0-9]{1,2}[A-Z]{0,3}[0-9]{4}$');
  static final RegExp _aadhaarRegex = RegExp(r'^[2-9]\d{11}$');
  static final RegExp _panRegex =
      RegExp(r'^[A-Z]{3}[CPHFATBLJG][A-Z][0-9]{4}[A-Z]$');
  static final RegExp _dlRegex = RegExp(r'^[A-Z]{2}[0-9]{2}[0-9A-Z]{6,13}$');
  static final RegExp _ifscRegex = RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$');
  static final RegExp _bankAccRegex = RegExp(r'^\d{9,18}$');

  static String normalizeIndianMobile(String? value) {
    final cleaned = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (cleaned.length == 12 && cleaned.startsWith('91')) {
      return cleaned.substring(2);
    }
    if (cleaned.length == 11 && cleaned.startsWith('0')) {
      return cleaned.substring(1);
    }
    return cleaned;
  }

  static String? requiredField(String? value, {String label = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required.';
    }
    return null;
  }

  static String? personName(String? value, {String label = 'Full name'}) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return '$label is required.';
    if (v.length < 2) return '$label must be at least 2 characters.';
    return null;
  }

  static String? indianMobile(String? value) {
    final local10 = normalizeIndianMobile(value);
    if (local10.isEmpty) return 'Mobile number is required.';
    if (!_indianMobileRegex.hasMatch(local10)) {
      return 'Enter a valid 10-digit Indian mobile number.';
    }
    return null;
  }

  static String? emailAddress(String? value, {bool required = false}) {
    final v = (value ?? '').trim();
    if (v.isEmpty) {
      return required ? 'Email address is required.' : null;
    }
    if (!_emailRegex.hasMatch(v)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? indianPincode(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'PIN code is required.';
    if (!_pincodeRegex.hasMatch(v)) {
      return 'Enter a valid 6-digit Indian PIN code.';
    }
    return null;
  }

  static String? otpCode(String? value, {int length = 4}) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'OTP is required.';
    if (v.length != length || !_otpRegex.hasMatch(v)) {
      return 'Enter a valid $length-digit OTP.';
    }
    return null;
  }

  static String? vehicleRegistration(String? value) {
    final v = (value ?? '').trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    if (v.isEmpty) return 'Vehicle registration number is required.';
    if (!_vehicleNumberRegex.hasMatch(v)) {
      return 'Enter a valid registration plate (e.g., KA01AB1234).';
    }
    return null;
  }

  static String? aadhaarNumber(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return 'Aadhaar number is required.';
    if (!_aadhaarRegex.hasMatch(digits) ||
        RegExp(r'^(\d)\1{11}$').hasMatch(digits)) {
      return 'Enter a valid 12-digit Aadhaar number.';
    }
    return null;
  }

  static String? panNumber(String? value) {
    final v = (value ?? '').trim().toUpperCase();
    if (v.isEmpty) return 'PAN number is required.';
    if (!_panRegex.hasMatch(v)) {
      return 'Enter a valid 10-character PAN (e.g., ABCPD1234F).';
    }
    return null;
  }

  static String? drivingLicenceNumber(String? value) {
    final v =
        (value ?? '').trim().toUpperCase().replaceAll(RegExp(r'[\s-]+'), '');
    if (v.isEmpty) return 'Driving licence number is required.';
    if (!_dlRegex.hasMatch(v)) {
      return 'Enter a valid Driving Licence number (e.g., KA0120180012345).';
    }
    return null;
  }

  static String? ifscCode(String? value) {
    final v = (value ?? '').trim().toUpperCase();
    if (v.isEmpty) return 'IFSC code is required.';
    if (!_ifscRegex.hasMatch(v)) {
      return 'Enter a valid 11-character IFSC code (e.g., SBIN0001234).';
    }
    return null;
  }

  static String? bankAccountNumber(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\s+'), '');
    if (digits.isEmpty) return 'Bank account number is required.';
    if (!_bankAccRegex.hasMatch(digits)) {
      return 'Bank account number must be 9–18 digits.';
    }
    return null;
  }

  static String? dateOfBirth18Plus(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Date of birth is required.';
    final parsed = DateTime.tryParse(v);
    if (parsed == null) return 'Enter a valid date (YYYY-MM-DD).';
    final now = DateTime.now();
    var age = now.year - parsed.year;
    if (now.month < parsed.month ||
        (now.month == parsed.month && now.day < parsed.day)) {
      age -= 1;
    }
    if (age < 18 || age > 75) {
      return 'Partner must be between 18 and 75 years old.';
    }
    return null;
  }

  static String? drivingLicenceIssueDate(String? issueRaw,
      {String? expiryRaw}) {
    final issueStr = (issueRaw ?? '').trim();
    if (issueStr.isEmpty) return null;
    final issue = DateTime.tryParse(issueStr);
    if (issue == null) return 'Enter a valid issue date (YYYY-MM-DD).';
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final issueDate = DateTime(issue.year, issue.month, issue.day);
    if (issueDate.isAfter(todayDate)) {
      return 'Issue date cannot be in the future.';
    }
    final expStr = (expiryRaw ?? '').trim();
    if (expStr.isNotEmpty) {
      final exp = DateTime.tryParse(expStr);
      if (exp != null) {
        final expDate = DateTime(exp.year, exp.month, exp.day);
        if (!expDate.isAfter(issueDate)) {
          return 'Issue date must be before expiry date.';
        }
      }
    }
    return null;
  }

  static String? drivingLicenceExpiry(String? expiryRaw, {String? issueRaw}) {
    final expStr = (expiryRaw ?? '').trim();
    if (expStr.isEmpty) return 'Licence expiry date is required.';
    final exp = DateTime.tryParse(expStr);
    if (exp == null) return 'Enter a valid expiry date (YYYY-MM-DD).';
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final expDate = DateTime(exp.year, exp.month, exp.day);
    if (!expDate.isAfter(todayDate)) {
      return 'Driving licence is expired. Upload an unexpired licence.';
    }
    final issueStr = (issueRaw ?? '').trim();
    if (issueStr.isNotEmpty) {
      final issue = DateTime.tryParse(issueStr);
      if (issue == null) return 'Enter a valid issue date (YYYY-MM-DD).';
      final issueDate = DateTime(issue.year, issue.month, issue.day);
      if (issueDate.isAfter(todayDate)) {
        return 'Issue date cannot be in the future.';
      }
      if (!expDate.isAfter(issueDate)) {
        return 'Expiry date must be after issue date.';
      }
    }
    return null;
  }

  static String maskAadhaar(String? raw) {
    final digits = (raw ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.length < 4) return 'XXXX XXXX XXXX';
    return 'XXXX XXXX ${digits.substring(digits.length - 4)}';
  }

  static String maskPan(String? raw) {
    final clean = (raw ?? '').trim().toUpperCase();
    if (clean.isEmpty) return '';
    if (clean.length <= 4) return 'XXXXXX';
    return '${clean.substring(0, 2)}XXX${clean.substring(clean.length - 4)}';
  }

  static String maskBankAccount(String? raw) {
    final clean = (raw ?? '').replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return '';
    if (clean.length <= 4) return 'XXXX';
    return 'XXXX${clean.substring(clean.length - 4)}';
  }

  static String maskDrivingLicence(String? raw) {
    final clean =
        (raw ?? '').trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return '';
    if (clean.length <= 6) return 'XXXXXX';
    return '${clean.substring(0, 4)}XXXX${clean.substring(clean.length - 3)}';
  }
}
