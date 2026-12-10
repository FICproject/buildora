import '../../domain/entities/customer_user.dart';

/// Data model parsing Customer objects returned by `/auth/verify-otp`, `/auth/session`,
/// and `/customer/profile`.
class CustomerUserModel extends CustomerUser {
  const CustomerUserModel({
    required super.id,
    required super.name,
    required super.phone,
    super.email,
    super.isPhoneVerified,
    super.isEmailVerified,
    super.gstin,
    super.businessName,
    super.walletBalance,
    super.rewardPoints,
    super.status,
    super.role,
    super.createdAt,
  });

  factory CustomerUserModel.fromJson(Map<String, dynamic> json) {
    return CustomerUserModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      isPhoneVerified: json['isPhoneVerified'] as bool? ?? true,
      isEmailVerified: json['isEmailVerified'] as bool? ?? false,
      gstin: (json['gstin'] ?? '').toString(),
      businessName: (json['businessName'] ?? '').toString(),
      walletBalance: (json['walletBalance'] as num?)?.toDouble() ?? 0,
      rewardPoints: (json['rewardPoints'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? 'ACTIVE').toString(),
      role: (json['role'] ?? 'CONTRACTOR').toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

/// Response returned by `POST /api/v1/auth/request-otp`.
class OtpRequestResult {
  final bool success;
  final String message;
  final int cooldownSeconds;
  final int expiresInSeconds;
  final int? retryAfterSeconds;
  final String? code;
  final String? otpMode;
  final String? devOtp;

  const OtpRequestResult({
    required this.success,
    required this.message,
    this.cooldownSeconds = 30,
    this.expiresInSeconds = 300,
    this.retryAfterSeconds,
    this.code,
    this.otpMode,
    this.devOtp,
  });

  factory OtpRequestResult.fromJson(
    Map<String, dynamic> json, {
    required bool allowDevOtpDisplay,
  }) {
    final otpMode = json['otpMode']?.toString();
    final isDevPayload = allowDevOtpDisplay && otpMode == 'development';
    final rawDevOtp = isDevPayload
        ? (json['devOtp'] ?? json['devOtpHint'])?.toString()
        : null;

    return OtpRequestResult(
      success: json['success'] as bool? ?? false,
      message: (json['message'] ?? 'OTP sent successfully.').toString(),
      cooldownSeconds: (json['cooldownSeconds'] as num?)?.toInt() ?? 30,
      expiresInSeconds: (json['expiresInSeconds'] as num?)?.toInt() ?? 300,
      retryAfterSeconds: (json['retryAfterSeconds'] as num?)?.toInt(),
      code: json['code']?.toString(),
      otpMode: isDevPayload ? otpMode : null,
      devOtp: (rawDevOtp != null && RegExp(r'^\d{4}$').hasMatch(rawDevOtp))
          ? rawDevOtp
          : null,
    );
  }
}

class NameMismatchInfo {
  final String existingName;
  final String submittedName;

  const NameMismatchInfo({
    required this.existingName,
    required this.submittedName,
  });
}

/// Response returned by `POST /api/v1/auth/verify-otp`.
class AuthSessionResult {
  final bool success;
  final String message;
  final String accessToken;
  final String? refreshToken;
  final int? expiresIn;
  final int? refreshExpiresIn;
  final CustomerUserModel? user;
  final NameMismatchInfo? nameMismatch;

  const AuthSessionResult({
    required this.success,
    required this.message,
    required this.accessToken,
    this.refreshToken,
    this.expiresIn,
    this.refreshExpiresIn,
    this.user,
    this.nameMismatch,
  });

  factory AuthSessionResult.fromJson(Map<String, dynamic> json) {
    final userRaw = json['user'];
    final mismatchRaw = json['nameMismatch'];
    NameMismatchInfo? parsedMismatch;
    if (mismatchRaw is Map<String, dynamic>) {
      final existing = (mismatchRaw['existingName'] ?? '').toString().trim();
      final submitted = (mismatchRaw['submittedName'] ?? '').toString().trim();
      if (existing.isNotEmpty && submitted.isNotEmpty) {
        parsedMismatch = NameMismatchInfo(
          existingName: existing,
          submittedName: submitted,
        );
      }
    }
    return AuthSessionResult(
      success: json['success'] as bool? ?? false,
      message: (json['message'] ?? 'Authentication successful').toString(),
      accessToken: (json['token'] ?? json['accessToken'] ?? '').toString(),
      refreshToken: json['refreshToken']?.toString(),
      expiresIn: (json['expiresIn'] as num?)?.toInt(),
      refreshExpiresIn: (json['refreshExpiresIn'] as num?)?.toInt(),
      user: userRaw is Map<String, dynamic>
          ? CustomerUserModel.fromJson(userRaw)
          : null,
      nameMismatch: parsedMismatch,
    );
  }
}
