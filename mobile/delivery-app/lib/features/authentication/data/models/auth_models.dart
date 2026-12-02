import '../../domain/entities/delivery_partner_user.dart';
import '../../domain/repositories/auth_repository.dart';

class DeliveryPartnerUserModel extends DeliveryPartnerUser {
  const DeliveryPartnerUserModel({
    required super.id,
    required super.tenantId,
    required super.fullName,
    required super.phone,
    super.email,
    required super.city,
    required super.state,
    required super.pincode,
    super.referralCode,
    required super.role,
    required super.status,
    required super.kycStatus,
    super.rejectionReason,
    super.suspensionReason,
    required super.isPhoneVerified,
    required super.termsAccepted,
    super.lastLoginAt,
    super.createdAt,
  });

  factory DeliveryPartnerUserModel.fromJson(Map<String, dynamic> json) {
    final fullName = (json['fullName'] ?? json['name'] ?? '').toString().trim();
    return DeliveryPartnerUserModel(
      id: (json['id'] ?? '').toString(),
      tenantId: (json['tenantId'] ?? 'tenant-blr-01').toString(),
      fullName: fullName,
      phone: (json['phone'] ?? '').toString(),
      email: json['email']?.toString(),
      city: (json['city'] ?? '').toString(),
      state: (json['state'] ?? '').toString(),
      pincode: (json['pincode'] ?? '').toString(),
      referralCode: json['referralCode']?.toString(),
      role: (json['role'] ?? '').toString(),
      status: parseDeliveryPartnerStatus(json['status']?.toString()),
      kycStatus: (json['kycStatus'] ?? 'NOT_SUBMITTED').toString(),
      rejectionReason: json['rejectionReason']?.toString(),
      suspensionReason: json['suspensionReason']?.toString(),
      isPhoneVerified: json['isPhoneVerified'] == true,
      termsAccepted: json['termsAccepted'] == true,
      lastLoginAt: json['lastLoginAt']?.toString(),
      createdAt: json['createdAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenantId': tenantId,
        'fullName': fullName,
        'name': fullName,
        'phone': phone,
        if (email != null) 'email': email,
        'city': city,
        'state': state,
        'pincode': pincode,
        if (referralCode != null) 'referralCode': referralCode,
        'role': role,
        'status': deliveryPartnerStatusToWire(status),
        'kycStatus': kycStatus,
        if (rejectionReason != null) 'rejectionReason': rejectionReason,
        if (suspensionReason != null) 'suspensionReason': suspensionReason,
        'isPhoneVerified': isPhoneVerified,
        'termsAccepted': termsAccepted,
        if (lastLoginAt != null) 'lastLoginAt': lastLoginAt,
        if (createdAt != null) 'createdAt': createdAt,
      };
}

class AuthPayloadParser {
  AuthPayloadParser._();

  static OtpRequestResult parseOtpRequest(Map<String, dynamic> json) {
    return OtpRequestResult(
      phone: (json['phone'] ?? '').toString(),
      purpose: (json['purpose'] ?? 'LOGIN').toString(),
      challengeToken: (json['challengeToken'] ?? '').toString(),
      expiresInSeconds: (json['expiresInSeconds'] as num?)?.toInt() ?? 300,
      resendAfterSeconds: (json['resendAfterSeconds'] as num?)?.toInt() ?? 30,
      devMode: json['devMode'] == true,
      devOtp: json['devOtp']?.toString(),
      message: (json['message'] ?? 'OTP sent successfully.').toString(),
    );
  }

  static OtpVerifyResult parseOtpVerify(
    Map<String, dynamic> json, {
    String fallbackPurpose = 'LOGIN',
  }) {
    final partnerMap = json['partner'];
    DeliveryPartnerUser? partner;
    if (partnerMap is Map<String, dynamic>) {
      partner = DeliveryPartnerUserModel.fromJson(partnerMap);
    }

    return OtpVerifyResult(
      purpose: (json['purpose'] ?? fallbackPurpose).toString(),
      phoneVerified: json['phoneVerified'] == true || partner != null,
      registrationToken: json['registrationToken']?.toString(),
      accessToken: json['token']?.toString(),
      refreshToken: json['refreshToken']?.toString(),
      expiresIn: (json['expiresIn'] as num?)?.toInt(),
      partner: partner,
      accountStatus: json['accountStatus']?.toString(),
      message: (json['message'] ?? 'Verification complete.').toString(),
    );
  }

  static AuthSessionResult parseSession(Map<String, dynamic> json) {
    final authenticated = json['authenticated'] == true;
    final partnerRaw = json['partner'];
    DeliveryPartnerUser? partner;
    if (partnerRaw is Map<String, dynamic>) {
      partner = DeliveryPartnerUserModel.fromJson(partnerRaw);
    }
    final role = (json['role'] ?? partner?.role ?? '').toString();
    if (!authenticated || partner == null || role != 'DELIVERY_PARTNER') {
      return const AuthSessionResult(authenticated: false);
    }
    return AuthSessionResult(
      authenticated: true,
      partner: partner,
      accountStatus:
          json['accountStatus']?.toString() ?? partner.accountStatusCode,
    );
  }
}
