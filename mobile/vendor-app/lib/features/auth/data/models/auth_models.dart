import 'package:equatable/equatable.dart';

import '../../../../core/auth/auth_state.dart';

/// Backend OTP channels verified in `VendorController` (`vendor.controller.ts`).
enum VendorOtpType {
  registrationEmail('REGISTRATION_EMAIL'),
  registrationMobile('REGISTRATION_MOBILE'),
  login('LOGIN'),
  passwordReset('PASSWORD_RESET');

  const VendorOtpType(this.apiValue);
  final String apiValue;
}

/// Business classification options matching `@buildora/validation` (`ALLOWED_BUSINESS_TYPES`).
enum VendorBusinessType {
  manufacturer('MANUFACTURER', 'Manufacturer'),
  distributor('DISTRIBUTOR', 'Distributor'),
  wholesaler('WHOLESALER', 'Wholesaler'),
  dealer('DEALER', 'Dealer'),
  retailer('RETAILER', 'Retailer'),
  other('OTHER', 'Other');

  const VendorBusinessType(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

/// Constitution types matching `@buildora/validation` (`ALLOWED_BUSINESS_REGISTRATION_TYPES`).
enum VendorBusinessRegistrationType {
  privateLimited('PRIVATE_LIMITED', 'Private Limited'),
  publicLimited('PUBLIC_LIMITED', 'Public Limited'),
  llp('LLP', 'LLP'),
  partnership('PARTNERSHIP', 'Partnership Firm'),
  proprietorship('PROPRIETORSHIP', 'Sole Proprietorship'),
  other('OTHER', 'Other');

  const VendorBusinessRegistrationType(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

class OtpRequestResponse extends Equatable {
  const OtpRequestResponse({
    required this.success,
    required this.message,
    required this.cooldownSeconds,
    this.deliveryProvider,
    this.devOtpHint,
  });

  final bool success;
  final String message;
  final int cooldownSeconds;
  final String? deliveryProvider;
  final String? devOtpHint;

  factory OtpRequestResponse.fromJson(Map<String, dynamic> json) {
    return OtpRequestResponse(
      success: json['success'] != false,
      message: json['message']?.toString() ?? 'Verification code sent.',
      cooldownSeconds: (json['cooldownSeconds'] as num?)?.toInt() ?? 60,
      deliveryProvider: json['deliveryProvider']?.toString(),
      devOtpHint: json['devOtpHint']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        success,
        message,
        cooldownSeconds,
        deliveryProvider,
        devOtpHint,
      ];
}

class OtpVerifyResponse extends Equatable {
  const OtpVerifyResponse({
    required this.success,
    required this.message,
    required this.isVerified,
  });

  final bool success;
  final String message;
  final bool isVerified;

  factory OtpVerifyResponse.fromJson(Map<String, dynamic> json) {
    return OtpVerifyResponse(
      success: json['success'] != false,
      message: json['message']?.toString() ?? 'OTP verified.',
      isVerified: json['isVerified'] == true,
    );
  }

  @override
  List<Object?> get props => <Object?>[success, message, isVerified];
}

class AuthSessionResult extends Equatable {
  const AuthSessionResult({
    required this.accessToken,
    required this.vendor,
    this.refreshToken,
    this.expiresInSeconds,
    this.message,
    this.redirectTo,
  });

  final String accessToken;
  final String? refreshToken;
  final int? expiresInSeconds;
  final VendorSessionSummary vendor;
  final String? message;
  final String? redirectTo;

  factory AuthSessionResult.fromJson(
    Map<String, dynamic> json, {
    required String fallbackTenantId,
  }) {
    final token =
        json['token']?.toString() ?? json['accessToken']?.toString() ?? '';
    final refreshToken = json['refreshToken']?.toString();
    final vendor = VendorSessionSummary.fromJson(
      json,
      fallbackTenantId: fallbackTenantId,
      fallbackStatus: json['status']?.toString(),
      fallbackRedirectTo: json['redirectTo']?.toString(),
    );
    return AuthSessionResult(
      accessToken: token,
      refreshToken: refreshToken,
      expiresInSeconds: (json['expiresIn'] as num?)?.toInt(),
      vendor: vendor,
      message: json['message']?.toString(),
      redirectTo: json['redirectTo']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        accessToken,
        refreshToken,
        expiresInSeconds,
        vendor,
        message,
        redirectTo,
      ];
}

class PincodeLookupResult extends Equatable {
  const PincodeLookupResult({
    required this.pincode,
    required this.country,
    required this.state,
    required this.city,
    required this.district,
    this.localities = const <String>[],
  });

  final String pincode;
  final String country;
  final String state;
  final String city;
  final String district;
  final List<String> localities;

  factory PincodeLookupResult.fromJson(Map<String, dynamic> json) {
    final rawLocalities = json['localities'];
    final localities = rawLocalities is List
        ? rawLocalities
            .map((dynamic e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList()
        : const <String>[];
    return PincodeLookupResult(
      pincode: json['pincode']?.toString() ?? '',
      country: json['country']?.toString() ?? 'India',
      state: json['state']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      district: json['district']?.toString() ?? json['city']?.toString() ?? '',
      localities: localities,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        pincode,
        country,
        state,
        city,
        district,
        localities,
      ];
}

class RegistrationStep1Request {
  const RegistrationStep1Request({
    required this.ownerName,
    required this.email,
    required this.phone,
    required this.password,
    required this.confirmPassword,
  });

  final String ownerName;
  final String email;
  final String phone;
  final String password;
  final String confirmPassword;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ownerName': ownerName,
        'email': email,
        'phone': phone,
        'password': password,
        'confirmPassword': confirmPassword,
      };
}

class RegistrationDraftPayload {
  const RegistrationDraftPayload({
    required this.ownerName,
    required this.email,
    required this.phone,
    required this.isEmailVerified,
    required this.isPhoneVerified,
    required this.legalBusinessName,
    required this.storeName,
    required this.businessType,
    required this.businessRegistrationType,
    this.yearOfEstablishment = '',
    this.website = '',
    this.description = '',
    this.country = 'India',
    this.state = '',
    this.district = '',
    this.city = '',
    this.area = '',
    this.pincode = '',
    this.completeAddress = '',
    this.termsAccepted = false,
    this.privacyAccepted = false,
    required this.currentStep,
  });

  final String ownerName;
  final String email;
  final String phone;
  final bool isEmailVerified;
  final bool isPhoneVerified;
  final String legalBusinessName;
  final String storeName;
  final String businessType;
  final String businessRegistrationType;
  final String yearOfEstablishment;
  final String website;
  final String description;
  final String country;
  final String state;
  final String district;
  final String city;
  final String area;
  final String pincode;
  final String completeAddress;
  final bool termsAccepted;
  final bool privacyAccepted;
  final int currentStep;

  Map<String, dynamic> toJson({String? vendorId}) => <String, dynamic>{
        if (vendorId != null && vendorId.isNotEmpty) 'vendorId': vendorId,
        'currentStep': currentStep,
        'wizardData': <String, dynamic>{
          'ownerName': ownerName,
          'email': email,
          'phone': phone,
          'isEmailVerified': isEmailVerified,
          'isPhoneVerified': isPhoneVerified,
          if (legalBusinessName.isNotEmpty)
            'legalBusinessName': legalBusinessName,
          if (storeName.isNotEmpty) 'storeName': storeName,
          if (businessType.isNotEmpty) 'businessType': businessType,
          if (businessRegistrationType.isNotEmpty)
            'businessRegistrationType': businessRegistrationType,
          if (yearOfEstablishment.isNotEmpty)
            'yearOfEstablishment': yearOfEstablishment,
          if (website.isNotEmpty) 'website': website,
          if (description.isNotEmpty) 'description': description,
          'country': country,
          if (state.isNotEmpty) 'state': state,
          if (district.isNotEmpty) 'district': district,
          if (city.isNotEmpty) 'city': city,
          if (area.isNotEmpty) 'area': area,
          if (pincode.isNotEmpty) 'pincode': pincode,
          if (completeAddress.isNotEmpty) 'completeAddress': completeAddress,
          'termsAccepted': termsAccepted,
          'privacyAccepted': privacyAccepted,
          'currentStep': currentStep,
        },
      };
}
