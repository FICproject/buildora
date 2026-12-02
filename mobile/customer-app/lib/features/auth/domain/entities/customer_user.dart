import 'package:equatable/equatable.dart';
import '../../../../constants/app_constants.dart';

/// Authenticated BUILDORA 60 customer profile entity.
class CustomerUser extends Equatable {
  final String id;
  final String name;
  final String phone;
  final String email;
  final bool isPhoneVerified;
  final bool isEmailVerified;
  final String gstin;
  final String businessName;
  final double walletBalance;
  final int rewardPoints;
  final String status;
  final String role;
  final DateTime? createdAt;

  const CustomerUser({
    required this.id,
    required this.name,
    required this.phone,
    this.email = '',
    this.isPhoneVerified = true,
    this.isEmailVerified = false,
    this.gstin = '',
    this.businessName = '',
    this.walletBalance = 0,
    this.rewardPoints = 0,
    this.status = 'ACTIVE',
    this.role = 'CONTRACTOR',
    this.createdAt,
  });

  bool get isSuspended =>
      status.toUpperCase() == 'BLOCKED' || status.toUpperCase() == 'SUSPENDED';

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'name': name,
        'phone': phone,
        'email': email,
        'isPhoneVerified': isPhoneVerified,
        'isEmailVerified': isEmailVerified,
        'gstin': gstin,
        'businessName': businessName,
        'walletBalance': walletBalance,
        'rewardPoints': rewardPoints,
        'status': status,
        'role': role,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      };

  @override
  List<Object?> get props => [
        id,
        name,
        phone,
        email,
        isPhoneVerified,
        isEmailVerified,
        gstin,
        businessName,
        walletBalance,
        rewardPoints,
        status,
        role,
        createdAt,
      ];
}

/// Supported / selectable country dialing configuration aligned with backend rules.
class AuthCountry extends Equatable {
  final String isoCode;
  final String name;
  final String dialCode;
  final int minLength;
  final int maxLength;
  final bool isSupported;
  final String exampleHint;

  const AuthCountry({
    required this.isoCode,
    required this.name,
    required this.dialCode,
    required this.minLength,
    required this.maxLength,
    required this.isSupported,
    required this.exampleHint,
  });

  static const AuthCountry india = AuthCountry(
    isoCode: 'IN',
    name: 'India',
    dialCode: '+91',
    minLength: 10,
    maxLength: 10,
    isSupported: true,
    exampleHint: '9876543210',
  );

  static const List<AuthCountry> selectableCountries = [
    india,
    AuthCountry(
      isoCode: 'AE',
      name: 'United Arab Emirates',
      dialCode: '+971',
      minLength: 9,
      maxLength: 9,
      isSupported: false,
      exampleHint: '501234567',
    ),
    AuthCountry(
      isoCode: 'SG',
      name: 'Singapore',
      dialCode: '+65',
      minLength: 8,
      maxLength: 8,
      isSupported: false,
      exampleHint: '81234567',
    ),
    AuthCountry(
      isoCode: 'US',
      name: 'United States',
      dialCode: '+1',
      minLength: 10,
      maxLength: 10,
      isSupported: false,
      exampleHint: '4155550132',
    ),
    AuthCountry(
      isoCode: 'GB',
      name: 'United Kingdom',
      dialCode: '+44',
      minLength: 10,
      maxLength: 10,
      isSupported: false,
      exampleHint: '7700900123',
    ),
  ];

  /// Validates and normalizes phone input for this country without treating
  /// non-Indian international numbers as 10-digit Indian mobile numbers.
  String? validateMobile(String rawInput) {
    final digits = rawInput.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return 'Please enter your mobile number.';
    }
    if (!isSupported) {
      return 'BUILDORA 60 currently serves India (+91) numbers only. Please switch country code to India (+91).';
    }
    if (digits.length != 10) {
      return 'Enter a valid 10-digit Indian mobile number.';
    }
    if (!AppConstants.indianMobileRegex.hasMatch(digits)) {
      return 'Indian mobile numbers must start with 6, 7, 8, or 9.';
    }
    return null;
  }

  /// Masks a mobile number for display on OTP screens (e.g., `+91 ******3210`).
  static String maskMobile({
    required String dialCode,
    required String rawDigits,
  }) {
    final clean = rawDigits.replaceAll(RegExp(r'\D'), '');
    if (clean.length < 4) return '$dialCode ****';
    final maskedPrefix = '*' * (clean.length - 4);
    final lastFour = clean.substring(clean.length - 4);
    return '$dialCode $maskedPrefix$lastFour';
  }

  @override
  List<Object?> get props =>
      [isoCode, name, dialCode, minLength, maxLength, isSupported];
}
