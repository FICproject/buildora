import 'dart:typed_data';

import '../../auth/domain/vendor_validators.dart';

class GstinValidationResult {
  const GstinValidationResult({
    required this.isValid,
    this.error,
    this.normalized,
    this.checksumValid = false,
    this.warning,
  });

  final bool isValid;
  final String? error;
  final String? normalized;
  final bool checksumValid;
  final String? warning;
}

class DetectedFileSignature {
  const DetectedFileSignature({
    required this.mimeType,
    required this.extension,
  });

  final String mimeType;
  final String extension;
}

/// Dart port of Step 4 & Step 5 KYC, Tax, Bank, and Binary Magic-Byte validators
/// from `packages/validation/src/index.ts`.
abstract final class KycValidators {
  static final RegExp _aadhaarRegex = RegExp(r'^[2-9][0-9]{11}$');
  static final RegExp _panRegex = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$');
  static final RegExp _gstinRegex = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
  );
  static final RegExp _udyamRegex = RegExp(
    r'^UDYAM-[A-Z]{2}-[0-9]{2}-[0-9]{7}$',
  );
  static final RegExp _ifscRegex = RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$');
  static final RegExp _bankAccountRegex = RegExp(r'^[0-9]{9,18}$');
  static final RegExp _bankNameRegex = RegExp(
    r"^[\p{L}\p{N}][\p{L}\p{N}\s.&'\-()]{1,79}$",
    unicode: true,
  );
  static final RegExp _letterRegex = RegExp(r'\p{L}', unicode: true);

  static const Set<String> _validGstStateCodes = <String>{
    '01',
    '02',
    '03',
    '04',
    '05',
    '06',
    '07',
    '08',
    '09',
    '10',
    '11',
    '12',
    '13',
    '14',
    '15',
    '16',
    '17',
    '18',
    '19',
    '20',
    '21',
    '22',
    '23',
    '24',
    '25',
    '26',
    '27',
    '28',
    '29',
    '30',
    '31',
    '32',
    '33',
    '34',
    '35',
    '36',
    '37',
    '38',
    '97',
    '99',
  };

  static const String _gstinCharset = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  static const List<String> _allowedConstitutionTypes = <String>[
    'PRIVATE_LIMITED',
    'PUBLIC_LIMITED',
    'LLP',
    'PARTNERSHIP',
    'PROPRIETORSHIP',
    'OTHER',
  ];

  static ValidationResult validateAadhaar(String raw) {
    if (raw.trim().isEmpty) {
      return const ValidationResult.invalid('Aadhaar Number is required.');
    }
    final clean = raw.replaceAll(RegExp(r'[\s-]+'), '').trim();
    if (!RegExp(r'^\d+$').hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Aadhaar Number must contain 12 numeric digits only.',
      );
    }
    if (clean.length != 12) {
      return const ValidationResult.invalid(
        'Aadhaar Number must be exactly 12 digits.',
      );
    }
    if (!_aadhaarRegex.hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Enter a valid 12-digit Aadhaar Number (cannot start with 0 or 1).',
      );
    }
    if (RegExp(r'^(\d)\1+$').hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Enter a valid 12-digit Aadhaar Number.',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validatePan(String raw) {
    if (raw.trim().isEmpty) {
      return const ValidationResult.invalid('Enter a valid 10-character PAN.');
    }
    final clean = raw.trim().toUpperCase();
    if (clean.length != 10 || !_panRegex.hasMatch(clean)) {
      return const ValidationResult.invalid('Enter a valid 10-character PAN.');
    }
    final fourthChar = clean[3];
    if (!RegExp(r'[CPHFATBLJG]').hasMatch(fourthChar)) {
      return const ValidationResult.invalid(
        'Invalid PAN entity code at 4th position (must be C, P, H, F, A, T, B, L, J, or G).',
      );
    }
    return ValidationResult.valid(clean);
  }

  static String computeGstinChecksum(String gstin14) {
    final clean = gstin14.trim().toUpperCase();
    if (clean.length < 14) return '';
    var factor = 1;
    var sum = 0;
    for (var i = 0; i < 14; i++) {
      final code = _gstinCharset.indexOf(clean[i]);
      if (code == -1) return '';
      final product = code * factor;
      sum += (product ~/ 36) + (product % 36);
      factor = factor == 1 ? 2 : 1;
    }
    final remainder = sum % 36;
    return _gstinCharset[(36 - remainder) % 36];
  }

  static GstinValidationResult validateGstin(
    String raw, {
    String? expectedPan,
    bool strictChecksum = false,
  }) {
    if (raw.trim().isEmpty) {
      return const GstinValidationResult(
        isValid: false,
        error: 'Enter a valid GSTIN.',
      );
    }
    final clean = raw.trim().toUpperCase();
    if (clean.length != 15 || !_gstinRegex.hasMatch(clean)) {
      return const GstinValidationResult(
        isValid: false,
        error: 'Enter a valid GSTIN.',
      );
    }
    if (expectedPan != null && expectedPan.trim().length == 10) {
      final cleanPan = expectedPan.trim().toUpperCase();
      if (clean.substring(2, 12) != cleanPan) {
        return const GstinValidationResult(
          isValid: false,
          error: 'GSTIN characters 3–12 must match your entered PAN.',
        );
      }
    }
    final stateCode = clean.substring(0, 2);
    if (!_validGstStateCodes.contains(stateCode)) {
      return const GstinValidationResult(
        isValid: false,
        error: 'GSTIN has an invalid Indian state code.',
      );
    }
    final panEntityCode = clean[5];
    if (!RegExp(r'[CPHFATBLJG]').hasMatch(panEntityCode)) {
      return const GstinValidationResult(
        isValid: false,
        error: 'Enter a valid GSTIN.',
      );
    }

    final expectedChecksum = computeGstinChecksum(clean);
    final checksumValid =
        expectedChecksum.isNotEmpty && clean[14] == expectedChecksum;

    if (strictChecksum && !checksumValid) {
      return const GstinValidationResult(
        isValid: false,
        checksumValid: false,
        error:
            'GSTIN checksum verification failed. Please check the 15th character.',
      );
    }

    return GstinValidationResult(
      isValid: true,
      normalized: clean,
      checksumValid: checksumValid,
      warning: checksumValid
          ? null
          : 'Structure matches GSTIN format, but check digit does not match Mod-36 checksum — verify against your GST REG-06 certificate.',
    );
  }

  static ValidationResult validateUdyamNumber(String raw) {
    if (raw.trim().isEmpty) {
      return const ValidationResult.invalid(
        'Udyam Registration Number is required.',
      );
    }
    final clean = raw.trim().toUpperCase();
    if (!_udyamRegex.hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Enter a valid Udyam Number in format UDYAM-XX-00-0000000 (e.g. UDYAM-KA-03-0012345).',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateApplicationReference(
    String raw, {
    String fieldLabel = 'Application Reference Number',
  }) {
    final clean = raw.trim().toUpperCase();
    if (clean.isEmpty) {
      return const ValidationResult.valid('');
    }
    if (clean.length < 6 ||
        clean.length > 35 ||
        !RegExp(r'^[A-Z0-9\-\/]+$').hasMatch(clean)) {
      return ValidationResult.invalid(
        '$fieldLabel must be 6–35 alphanumeric characters (letters, digits, \'-\' or \'/\').',
      );
    }
    return ValidationResult.valid(clean);
  }

  static bool isTradeLicenseRequired(String? businessRegistrationType) {
    final clean = (businessRegistrationType ?? '').trim().toUpperCase();
    if (clean.isEmpty) return true;
    return _allowedConstitutionTypes.contains(clean);
  }

  static ValidationResult validateBankName(String raw) {
    final clean = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) {
      return const ValidationResult.invalid('Bank Name is required.');
    }
    if (clean.length < 2 || clean.length > 80) {
      return const ValidationResult.invalid(
        'Bank Name must be between 2 and 80 characters.',
      );
    }
    if (!_bankNameRegex.hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Bank Name contains invalid characters.',
      );
    }
    if (_letterRegex.allMatches(clean).length < 2) {
      return const ValidationResult.invalid('Enter a valid Bank Name.');
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateBankAccount(String raw) {
    if (raw.trim().isEmpty) {
      return const ValidationResult.invalid('Bank account number is required.');
    }
    if (!_bankAccountRegex.hasMatch(raw)) {
      if (RegExp(r'\D').hasMatch(raw)) {
        return const ValidationResult.invalid(
          'Bank account number must contain numeric digits only.',
        );
      }
      return const ValidationResult.invalid(
        'Bank account number must be between 9 and 18 digits.',
      );
    }
    if (RegExp(r'^(\d)\1+$').hasMatch(raw)) {
      return const ValidationResult.invalid(
        'Enter a valid bank account number.',
      );
    }
    return ValidationResult.valid(raw);
  }

  static ValidationResult validateConfirmBankAccount(
    String accountNumber,
    String confirmAccountNumber,
  ) {
    if (confirmAccountNumber.isEmpty) {
      return const ValidationResult.invalid(
        'Please confirm your bank account number.',
      );
    }
    if (RegExp(r'\D').hasMatch(confirmAccountNumber)) {
      return const ValidationResult.invalid(
        'Confirm account number must contain numeric digits only.',
      );
    }
    if (accountNumber != confirmAccountNumber) {
      return const ValidationResult.invalid(
        'Bank account numbers do not match.',
      );
    }
    return ValidationResult.valid(confirmAccountNumber);
  }

  static ValidationResult validateIfsc(String raw) {
    if (raw.trim().isEmpty) {
      return const ValidationResult.invalid(
        'Enter a valid 11-character IFSC code.',
      );
    }
    final clean = raw.trim().toUpperCase();
    if (clean.length != 11 || !_ifscRegex.hasMatch(clean)) {
      return const ValidationResult.invalid(
        'Enter a valid 11-character IFSC code.',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateBankAccountType(String raw) {
    final clean = raw.trim().toUpperCase();
    if (clean != 'CURRENT' && clean != 'SAVINGS') {
      return const ValidationResult.invalid(
        'Select a valid bank account type (Current or Savings).',
      );
    }
    return ValidationResult.valid(clean);
  }

  static ValidationResult validateWarehouseNames(List<String> names) {
    final seen = <String>{};
    for (var i = 0; i < names.length; i++) {
      final clean = names[i].trim();
      if (clean.length < 2) {
        return ValidationResult.invalid(
          'Please enter a valid Warehouse Name (at least 2 characters) for location #${i + 1}.',
        );
      }
      final key = clean.toLowerCase();
      if (seen.contains(key)) {
        return ValidationResult.invalid(
          'Duplicate warehouse name "$clean". Each dispatch location must have a unique name.',
        );
      }
      seen.add(key);
    }
    return const ValidationResult.valid();
  }

  /// Inspects leading magic bytes to detect genuine JPEG, PNG, or WEBP image signatures.
  static DetectedFileSignature? detectImageSignature(Uint8List bytes) {
    if (bytes.length < 12) return null;

    if (bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff) {
      return const DetectedFileSignature(
        mimeType: 'image/jpeg',
        extension: 'jpg',
      );
    }

    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0d &&
        bytes[5] == 0x0a &&
        bytes[6] == 0x1a &&
        bytes[7] == 0x0a) {
      return const DetectedFileSignature(
        mimeType: 'image/png',
        extension: 'png',
      );
    }

    final riff = String.fromCharCodes(bytes.sublist(0, 4));
    final webp = String.fromCharCodes(bytes.sublist(8, 12));
    if (riff == 'RIFF' && webp == 'WEBP') {
      return const DetectedFileSignature(
        mimeType: 'image/webp',
        extension: 'webp',
      );
    }

    return null;
  }

  /// Inspects leading magic bytes to detect genuine PDF, JPEG, PNG, or WEBP document signatures.
  static DetectedFileSignature? detectKycDocumentSignature(Uint8List bytes) {
    if (bytes.length < 8) return null;

    if (bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2d) {
      return const DetectedFileSignature(
        mimeType: 'application/pdf',
        extension: 'pdf',
      );
    }

    return detectImageSignature(bytes);
  }

  static String maskAadhaar(String? aadhaar) {
    final digits = (aadhaar ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.length < 4) return 'XXXX XXXX XXXX';
    return 'XXXX XXXX ${digits.substring(digits.length - 4)}';
  }

  static String maskPan(String? pan) {
    final clean = (pan ?? '').trim().toUpperCase();
    if (clean.isEmpty) return '';
    if (clean.length <= 4) return 'XXXXXX';
    return '${clean.substring(0, 3)}XXXXXX${clean.substring(clean.length - 1)}';
  }

  static String maskBankAccount(String? accountNumber) {
    final clean = (accountNumber ?? '').replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return '';
    if (clean.length <= 4) return clean;
    return 'XXXX${clean.substring(clean.length - 4)}';
  }
}
