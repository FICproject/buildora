import 'package:equatable/equatable.dart';
import '../entities/delivery_partner_user.dart';

class OtpRequestResult extends Equatable {
  final String phone;
  final String purpose;
  final String challengeToken;
  final int expiresInSeconds;
  final int resendAfterSeconds;
  final bool devMode;
  final String? devOtp;
  final String message;

  const OtpRequestResult({
    required this.phone,
    required this.purpose,
    required this.challengeToken,
    required this.expiresInSeconds,
    required this.resendAfterSeconds,
    required this.devMode,
    this.devOtp,
    required this.message,
  });

  @override
  List<Object?> get props => [
        phone,
        purpose,
        challengeToken,
        expiresInSeconds,
        resendAfterSeconds,
        devMode,
        devOtp,
        message,
      ];
}

class OtpVerifyResult extends Equatable {
  final String purpose;
  final bool phoneVerified;
  final String? registrationToken;
  final String? accessToken;
  final String? refreshToken;
  final int? expiresIn;
  final DeliveryPartnerUser? partner;
  final String? accountStatus;
  final String message;

  const OtpVerifyResult({
    required this.purpose,
    required this.phoneVerified,
    this.registrationToken,
    this.accessToken,
    this.refreshToken,
    this.expiresIn,
    this.partner,
    this.accountStatus,
    required this.message,
  });

  @override
  List<Object?> get props => [
        purpose,
        phoneVerified,
        registrationToken,
        accessToken,
        refreshToken,
        expiresIn,
        partner,
        accountStatus,
        message,
      ];
}

class AuthSessionResult extends Equatable {
  final bool authenticated;
  final DeliveryPartnerUser? partner;
  final String? accountStatus;

  const AuthSessionResult({
    required this.authenticated,
    this.partner,
    this.accountStatus,
  });

  @override
  List<Object?> get props => [authenticated, partner, accountStatus];
}

class RegisterPartnerPayload {
  final String fullName;
  final String phone;
  final String? email;
  final String city;
  final String state;
  final String pincode;
  final String? referralCode;
  final bool termsAccepted;
  final String registrationToken;

  const RegisterPartnerPayload({
    required this.fullName,
    required this.phone,
    this.email,
    required this.city,
    required this.state,
    required this.pincode,
    this.referralCode,
    required this.termsAccepted,
    required this.registrationToken,
  });

  Map<String, dynamic> toJson() => {
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        if (email != null && email!.trim().isNotEmpty)
          'email': email!.trim().toLowerCase(),
        'city': city.trim(),
        'state': state.trim(),
        'pincode': pincode.trim(),
        if (referralCode != null && referralCode!.trim().isNotEmpty)
          'referralCode': referralCode!.trim().toUpperCase(),
        'termsAccepted': termsAccepted,
        'registrationToken': registrationToken,
      };
}

abstract class AuthRepository {
  Future<OtpRequestResult> requestOtp({
    required String phone,
    required String purpose,
  });

  Future<OtpVerifyResult> verifyOtp({
    required String phone,
    required String otp,
    required String purpose,
    String? challengeToken,
  });

  Future<OtpVerifyResult> registerPartner(RegisterPartnerPayload payload);

  Future<String?> refreshAccessToken(String refreshToken);

  Future<AuthSessionResult> fetchSession();

  Future<void> logout({String? refreshToken});
}
